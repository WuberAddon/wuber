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

-- 3 December 2026, noon, on the PC's clock
local DEC3 = os.time({ year = 2026, month = 12, day = 3, hour = 12 })

test("locale rounds t: a short date takes the shown language's month (Dez., déc., dic, dez, дек); English keeps 3 Dec", function()
	local want = { deDE = "3. Dez.", frFR = "3 déc.", esES = "3 dic", esMX = "3 dic", ptBR = "3 dez", ruRU = "3 дек" }
	for _, loc in ipairs({ "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU" }) do
		local w, c = client(loc)
		eq(c.W.UI.RaincheckDate(DEC3), want[loc], loc .. ": the raincheck's day")
		T.clean(w)
	end
	local w, c = client(nil)
	eq(c.W.UI.RaincheckDate(DEC3), "3 Dec", "English: as before")
	eq(c.W.Locale.ShortDate(DEC3), nil, "English: no translated date")
	T.clean(w)
end)

test("locale rounds t: the earnings heat map's key says less and more in the shown language", function()
	local want = { deDE = { "weniger", "mehr" }, frFR = { "moins", "plus" }, esES = { "menos", "más" }, ptBR = { "menos", "mais" }, ruRU = { "меньше", "больше" } }
	for _, loc in ipairs({ "deDE", "frFR", "esES", "ptBR", "ruRU" }) do
		local w, c = client(loc)
		local f = c.W.Driver.BuildRampKey(c.env.UIParent)
		eq(f.less:GetText(), want[loc][1], loc .. ": less")
		eq(f.more:GetText(), want[loc][2], loc .. ": more")
		T.clean(w)
	end
	local w, c = client(nil)
	local f = c.W.Driver.BuildRampKey(c.env.UIParent)
	eq(f.less:GetText(), "less", "English: less")
	eq(f.more:GetText(), "more", "English: more")
	T.clean(w)
end)

test("locale rounds t: the rider menu's Block... row is translated", function()
	local want = { deDE = "Sperren...", frFR = "Bloquer...", esES = "Bloquear...", ptBR = "Bloquear...", ruRU = "Заблокировать..." }
	for _, loc in ipairs({ "deDE", "frFR", "esES", "ptBR", "ruRU" }) do
		local w, c = client(loc)
		c.W.Driver.screens.menu(c.env.UIParent)
		ok(#c:findText(want[loc], true, true) > 0, loc .. ": the menu has " .. want[loc])
		eq(#c:findText("Block...", true, true), 0, loc .. ": no English Block...")
		T.clean(w)
	end
	local w, c = client(nil)
	c.W.Driver.screens.menu(c.env.UIParent)
	ok(#c:findText("Block...", true, true) > 0, "English: Block... as before")
	T.clean(w)
end)

-- the Trips tab with n paid rides; -> the count over the list
local function tripCount(loc, n)
	local w, c = client(loc, { class = "MAGE" })
	local W = c.W
	W.db.rides = {}
	for i = 1, n do W.db.rides[i] = { at = 1700000000 + i * 100, driver = "Anita Lift", dest = "Orgrimmar", price = 50000 } end
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.SelectTab("Trips")
	w:advance(1)
	W.UI.UpdateTrips()
	local text = W.UI.trips.hCount:GetText()
	T.clean(w)
	return text
end

test("locale rounds t: the Trips count says trips in the shown language, with its plural", function()
	eq(tripCount("deDE", 11), "11 Fahrten", "German")
	eq(tripCount("deDE", 1), "1 Fahrt", "German, one")
	eq(tripCount("frFR", 11), "11 trajets", "French")
	eq(tripCount("ruRU", 11), "11 поездок", "Russian, many")
	eq(tripCount("ruRU", 3), "3 поездки", "Russian, few")
	eq(tripCount("ptBR", 2), "2 viagens", "Portuguese")
	eq(tripCount(nil, 11), "11 trips", "English as before")
	eq(tripCount(nil, 1), "1 trip", "English, one, as before")
end)

test("locale rounds t: Trips' time saved writes hours and minutes in the shown language; English keeps 1h 50m", function()
	local want = { deDE = "1 Std. 50 Min.", frFR = "1 h 50 min", ruRU = "1 ч 50 мин", esES = "1 h 50 min" }
	for _, loc in ipairs({ "deDE", "frFR", "ruRU", "esES" }) do
		local w, c = client(loc)
		eq(c.W.UI.TripsHM(110 * 60), want[loc], loc .. ": 1 hour 50")
		eq(c.W.UI.TripsHM(42 * 60), (loc == "deDE" and "42 Min.") or (loc == "ruRU" and "42 мин") or "42 min", loc .. ": 42 minutes")
		T.clean(w)
	end
	local w, c = client(nil)
	eq(c.W.UI.TripsHM(110 * 60), "1h 50m", "English: as before")
	eq(c.W.UI.TripsHM(42 * 60), "42m", "English: minutes as before")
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

-- Home's "Usually here ..." hours after five evening rides at the given hour, on five days
local function usualHours(loc, hour)
	local w, c = client(loc, { class = "MAGE" })
	local W = c.W
	local base = c.env.time()
	W.db.rides, W.db.seenDrivers = {}, nil
	for back = 1, 5 do
		local t = os.date("*t", base)
		W.db.rides[back] = { at = os.time({ year = t.year, month = t.month, day = t.day - back, hour = hour, min = 30 }), dest = "Undercity" }
	end
	local text = W.Mod("UI.Rider.Home").usualHours()
	T.clean(w)
	return text
end

test("locale rounds t: Home's usual hours use the 24-hour form of the shown language; English keeps 7-8pm", function()
	eq(usualHours("deDE", 19), "19-20 Uhr", "German")
	eq(usualHours("frFR", 19), "19h-20h", "French")
	eq(usualHours("ptBR", 19), "19h-20h", "Portuguese")
	eq(usualHours("esES", 19), "19-20 h", "Spanish")
	eq(usualHours("ruRU", 19), "19:00-20:00", "Russian")
	eq(usualHours("deDE", 23), "23-0 Uhr", "German, past midnight")
	eq(usualHours(nil, 19), "7-8pm", "English as before")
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
	ok(#c:findText("^приглашения$", true) > 0, "the heading is the whole word")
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

-- the Settings home's one-line summaries, every switch on, effects light, advanced on
local function summaries(loc)
	local w, c = client(loc)
	local W = c.W
	W.db.autoAccept, W.db.advertOnline, W.db.mapPins, W.db.minimapHidden = true, true, true, false
	W.db.sound, W.db.plates, W.db.fx = true, true, "light"
	local adv = W.Advanced
	W.Advanced = function() return true end
	local Find = W.Mod("UI.Settings.Find")
	local out = { riding = Find.summary("riding"), driving = Find.summary("driving"), map = Find.summary("map"), sound = Find.summary("sound") }
	W.Advanced = adv
	T.clean(w)
	return out
end

test("locale rounds t: French settings summaries make on/off agree with each switch's name", function()
	local fr = summaries("frFR")
	ok(fr.riding:find("Acceptation auto activée", 1, true), "auto-accept: " .. fr.riding)
	ok(fr.driving:find("annonce activée", 1, true), "advert: " .. fr.driving)
	ok(fr.map:find("Repères de carte activés", 1, true) and fr.map:find("minicarte activée", 1, true), "map: " .. fr.map)
	ok(fr.sound:find("effets légers", 1, true) and fr.sound:find("badges activés", 1, true) and fr.sound:find("Son activé ", 1, true), "sound: " .. fr.sound)
	local de = summaries("deDE")
	ok(not de.map:find(": on", 1, true) and not de.map:find("on", 1, true), "German keeps its own plain words: " .. de.map)
	local en = summaries(nil)
	eq(en.map, "Map pins on · minimap on", "English map as before")
	eq(en.sound, "Sound on · effects light · badges on", "English sound as before")
	ok(en.riding:find("^Auto%-accept on · "), "English riding as before: " .. en.riding)
	ok(en.driving:find(" · advert on$"), "English driving as before: " .. en.driving)
end)

-- the Wrapped story's last slide (the summary): its kicker, for November
local function wrappedKicker(loc)
	local w, c = client(loc, { class = "MAGE" })
	local W = c.W
	local slides = W.Mod("UI.Rider.Wrapped").Slides({ name = W.L["November"], rides = 3, places = 2, saved = 0 })
	local kicker
	for _, s in ipairs(slides) do if s.summary then kicker = s.kicker end end
	T.clean(w)
	return kicker
end

test("locale rounds t: the Wrapped summary heading starts with a capital (Novembre en bref)", function()
	eq(wrappedKicker("frFR"), "Novembre en bref", "French")
	eq(wrappedKicker("esES"), "Noviembre en resumen", "Spanish")
	eq(wrappedKicker("deDE"), "November kurz gefasst", "German as before")
	eq(wrappedKicker(nil), "November in short", "English as before")
end)
