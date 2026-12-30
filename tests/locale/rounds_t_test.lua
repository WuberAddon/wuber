-- Group T of the language fixes after the six-language rounds (deDE ruRU frFR ptBR esES esMX): words a reader saw in
-- English, or wrong, on a translated client. Each test makes the client in that language (the real pack, the saved test
-- switch on, as tests/locale/k5_english_layout_test.lua does) and checks an English client still reads as before.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- a client whose game and Wuber are in loc (nil: English)
local function client(loc, opts0)
	local w = T.newWorld()
	local opts = { spot = "Orgrimmar", class = "WARLOCK", money = 100000, shards = 20, allowMissing = not T.HAVE_UI }
	for k, v in pairs(opts0 or {}) do opts[k] = v end
	if loc then
		w:setLocale(loc)
		opts.locale = loc
		opts.saved = { Wuber = { languageTest = true } }
		local prep = opts.prepare
		opts.prepare = function(env) env.GetLocale = function() return loc end if prep then prep(env) end end
	end
	local c = w:addClient(opts.name or "Lockale", opts)
	T.settle(w)
	eq(c.W.Locale.Code(), loc or "enUS", "the language Wuber shows")
	return w, c
end

local function keyOf(c)
	c.W.Drive.Heatmap = function() return { { wday = 3, hour = 20, copper = 29000, rides = 5, open = 60, asks = 6 } } end
	local hm = c.W.Driver.BuildHeatmap(c.env.UIParent)
	c.W.Driver.PaintHeatmap(hm, 7, "me")
	return hm.key
end

test("locale rounds t: the earnings heat map's key says less and more in the shown language", function()
	local want = { deDE = { "weniger", "mehr" }, frFR = { "moins", "plus" }, esES = { "menos", "más" }, ptBR = { "menos", "mais" }, ruRU = { "меньше", "больше" } }
	for _, loc in ipairs({ "deDE", "frFR", "esES", "ptBR", "ruRU" }) do
		local w, c = client(loc)
		local f = keyOf(c)
		eq(f.less:GetText(), want[loc][1], loc .. ": less")
		eq(f.more:GetText(), want[loc][2], loc .. ": more")
		T.clean(w)
	end
	local w, c = client(nil)
	local f = keyOf(c)
	eq(f.less:GetText(), "less", "English: less")
	eq(f.more:GetText(), "more", "English: more")
	T.clean(w)
end)

test("locale rounds t: the Group Finder's Searching... line is translated", function()
	local want = { deDE = "Suche läuft...", frFR = "Recherche...", ruRU = "Поиск...", ptBR = "Buscando..." }
	for _, loc in ipairs({ "deDE", "frFR", "ruRU", "ptBR" }) do
		local w, c = client(loc)
		eq(c.W.GroupFinder.DRAFT_WORDS.busy, want[loc], loc)
		T.clean(w)
	end
	local w, c = client(nil)
	eq(c.W.GroupFinder.DRAFT_WORDS.busy, "Searching...", "English as before")
	T.clean(w)
end)

test("locale rounds t: German Home's last-driver line has no double full stop after 'vor 7 Std.'", function()
	local key = "Last driver seen %s. Drivers appear here as soon as they open."
	local w, c = client("deDE")
	local line = c.W.Lf(key, c.W.Ago(7 * 3600))
	ok(line:find("vor 7 Std.", 1, true), "the time ago: " .. line)
	ok(not line:find("..", 1, true), "no double full stop: " .. line)
	T.clean(w)
	w, c = client(nil)
	eq(c.W.Lf(key, c.W.Ago(7 * 3600)), "Last driver seen " .. c.W.Ago(7 * 3600) .. ". Drivers appear here as soon as they open.", "English as before")
	T.clean(w)
end)

test("locale rounds t: a Russian settings heading keeps its first letter whole (no byte-wise upper-casing)", function()
	local w, c = client("ruRU")
	-- the game's upper() on one byte of a two-byte Cyrillic letter: the letter is broken (drawn as a box); whole
	-- UTF-8 text is upper-cased as the game does
	local upper = string.upper
	string.upper = function(s) if #s == 1 and s:byte() >= 128 then return "?" end return upper(s) end
	local okRun, err = pcall(function()
		c.W.UI.OpenSettings("driving")
		w:advance(1)
	end)
	string.upper = upper
	ok(okRun, tostring(err))
	ok(#c:findText("^Приглашения$", true) > 0, "the heading is the whole word, with a capital")
	eq(#c:findText("?\191\209\128", true, true), 0, "no broken first letter")
	T.clean(w)
	w, c = client(nil)
	c.W.UI.OpenSettings("driving")
	w:advance(1)
	ok(#c:findText("^Inviting$", true) > 0, "English: the heading's first letter upper-cased as before")
	T.clean(w)
end)

-- W.PlaceLabel on a client whose map names Winterspring with the given name (the German WoW Forever client: English)
local function zoneLabel(loc, clientName)
	local w, c = client(loc)
	local maps = c.env.C_Map
	local real = maps.GetMapInfo
	maps.GetMapInfo = function(id)
		if id == 1452 then return { mapID = 1452, name = clientName, mapType = 3, parentMapID = 1414, flags = 0 } end
		return real(id)
	end
	local text = c.W.PlaceLabel("Winterspring")
	maps.GetMapInfo = real
	T.clean(w)
	return text
end

test("locale rounds t: a zone the German client names in English (Winterspring) shows Wuber's German word", function()
	eq(zoneLabel("deDE", "Winterspring"), "Winterquell", "German client answering in English")
	eq(zoneLabel("deDE", "Winterquell"), "Winterquell", "German client answering in German")
	eq(zoneLabel("ruRU", "Зимние Ключи"), "Зимние Ключи", "Russian: the client's own name")
	eq(zoneLabel("frFR", "Berceau-de-l'Hiver"), "Berceau-de-l'Hiver", "French: the client's own name")
	eq(zoneLabel(nil, "Winterspring"), "Winterspring", "English: the English name, the identity")
end)
