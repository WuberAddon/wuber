-- Tests of the localisation framework (Core/Locale.lua: W.L, W.LC, W.Format, W.Lf, W.Plural, W.Locale) and of the
-- language files Wuber/Locales/<locale>.lua against the code's keys (tools/i18n/i18n.lua check). Loaded by
-- tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local I18N = assert(loadfile(T.dir .. "/../tools/i18n/i18n.lua"))("--lib")
local ROOT = T.dir .. "/.."
local WAITING = assert(loadfile(T.dir .. "/locale/waiting_words.lua"))()

local function client(locale, name)
	local w = T.newWorld()
	local c = w:addClient(name or "Lockale", { spot = "Orgrimmar", class = "MAGE", locale = locale, languageOn = true })
	return c.W, w, c
end

test("locale: an English client reads the English; a missing key is its own text", function()
	local W, w = client(nil)
	eq(W.Locale.Code(), "enUS", "enGB plays as English")
	eq(W.L["Open"], "Open", "a key with no translation")
	eq(W.LC("menu", "Open"), "Open", "a context key with no translation: its text")
	eq(W.Lf("%s is on the way", "Bob"), "Bob is on the way", "a format key")
	T.clean(w)
end)

test("locale: W.Format fills numbered places in any order, in plain Lua 5.1 as in the game", function()
	local W, w = client(nil)
	eq(W.Format("%2$s summons %1$s", "Bob", "Ana"), "Ana summons Bob", "two numbered places")
	eq(W.Format("%1$d%% of %2$s", 50, "the fare"), "50% of the fare", "a percent sign next to a numbered place")
	eq(W.Format("%s and %d", "x", 3), "x and 3", "plain places as string.format")
	T.clean(w)
end)

test("locale: a German pack translates, a broken translation falls back to the English", function()
	local W, w = client(nil)
	W.Locale.Use("deDE", function(L)
		L["Open"] = "Offen"
		L["menu: Open"] = "Öffnen"
		L["%s is on the way"] = "%s ist unterwegs"
		L["%d riders"] = "%d %d Fahrgäste"
	end)
	eq(W.Locale.Code(), "deDE", "shown language")
	eq(W.L["Open"], "Offen", "a label")
	eq(W.LC("menu", "Open"), "Öffnen", "a context key")
	eq(W.Lf("%s is on the way", "Bob"), "Bob ist unterwegs", "a format key")
	eq(W.Lf("%d riders", 3), "3 riders", "a translation with an extra place: the English")
	eq(W.Locale.fallbacks[1], "%d riders", "the fallback is noted (tests/run.lua fails a test that leaves one)")
	W.Locale.fallbacks = {} -- (on purpose: this test broke the line)
	eq(W.L["Close"], "Close", "an untranslated key stays English")
	W.Locale.Use("enUS")
	eq(W.L["Open"], "Open", "back to English: the translations are gone")
	T.clean(w)
end)

test("locale: Latin American Spanish reads the Spanish of Spain where its own file has no line", function()
	local W, w = client(nil)
	W.Locale.Use("esES", function(L) L["Open"] = "Abierto"; L["Close"] = "Cerrar" end)
	W.Locale.Use("esMX", function(L) L["Close"] = "Cerrar ya" end)
	eq(W.L["Close"], "Cerrar ya", "esMX's own line")
	eq(W.L["Open"], "Abierto", "esES's line where esMX has none")
	T.clean(w)
end)

test("locale: W.Plural picks each language's form (English 1/many, French 0-1, Russian one/few/many, Chinese one form)", function()
	local W, w = client(nil)
	eq(W.Plural(1, "%d Soul Shard", "%d Soul Shards"), "1 Soul Shard", "English one")
	eq(W.Plural(0, "%d Soul Shard", "%d Soul Shards"), "0 Soul Shards", "English zero")
	eq(W.Plural(5, "%d Soul Shard", "%d Soul Shards"), "5 Soul Shards", "English many")
	W.Locale.Use("ruRU", function(L)
		L["%d Soul Shard"] = "%d камень душ"
		L["plural few: %d Soul Shards"] = "%d камня душ"
		L["%d Soul Shards"] = "%d камней душ"
	end)
	eq(W.Plural(1, "%d Soul Shard", "%d Soul Shards"), "1 камень душ", "ruRU one")
	eq(W.Plural(21, "%d Soul Shard", "%d Soul Shards"), "21 камень душ", "ruRU one (21)")
	eq(W.Plural(3, "%d Soul Shard", "%d Soul Shards"), "3 камня душ", "ruRU few")
	eq(W.Plural(12, "%d Soul Shard", "%d Soul Shards"), "12 камней душ", "ruRU many (12)")
	eq(W.Plural(25, "%d Soul Shard", "%d Soul Shards"), "25 камней душ", "ruRU many")
	W.Locale.Use("frFR", function(L) L["%d Soul Shard"] = "%d fragment d'âme"; L["%d Soul Shards"] = "%d fragments d'âme" end)
	eq(W.Plural(0, "%d Soul Shard", "%d Soul Shards"), "0 fragment d'âme", "frFR: 0 is singular")
	W.Locale.Use("zhCN", function(L) L["%d Soul Shards"] = "%d个灵魂碎片" end)
	eq(W.Plural(1, "%d Soul Shard", "%d Soul Shards"), "1个灵魂碎片", "zhCN: one form")
	W.Locale.Use("enUS")
	T.clean(w)
end)

test("locale: a German client shows German from its file at load; the theme keeps Inter", function()
	local W, w = client("deDE")
	eq(W.Locale.Client(), "deDE", "the client's language")
	eq(W.Locale.Code(), "deDE", "shown")
	eq(W.Locale.font, nil, "no font change for a Latin language")
	ok(W.Theme.poppins ~= false, "Inter stays on")
	T.clean(w)
end)

test("locale: a Russian, Korean or Chinese client draws with the client's own font, not Latin-only Inter", function()
	for _, case in ipairs({ { "ruRU", "Fonts\\ARIALN.TTF" }, { "koKR", "Fonts\\2002.TTF" }, { "zhCN", "Fonts\\ARKai_T.ttf" }, { "zhTW", "Fonts\\ARKai_T.ttf" } }) do
		local W, w = client(case[1])
		local want = case[2]
		if case[1] ~= "ruRU" and type(W.STANDARD_TEXT_FONT) == "string" then want = W.STANDARD_TEXT_FONT end
		ok(W.Locale.font == want or (case[1] ~= "ruRU" and type(W.Locale.font) == "string"), case[1] .. " font: " .. tostring(W.Locale.font))
		eq(W.Theme.FONT, W.Locale.font, case[1] .. ": the theme's font")
		eq(W.Theme.poppins, false, case[1] .. ": Inter off")
		T.clean(w)
	end
end)

test("locale: Chinese or Korean text on a Latin client takes that script's font (Polestar's ScriptFont)", function()
	local W, w = client(nil)
	eq(W.Locale.ScriptFont("Ana"), nil, "Latin text: nothing")
	eq(W.Locale.ScriptFont("\229\176\143\230\152\142"), "Fonts\\ARKai_T.ttf", "Chinese")
	eq(W.Locale.ScriptFont("\234\185\128"), "Fonts\\2002.TTF", "Hangul")
	T.clean(w)
end)

test("locale: every language file holds every key of the code, with the English's places and codes", function()
	-- lenient: a text the code does not send through W.L yet may be missing (another pull request added it)
	local all, _, counts, n = I18N.check(ROOT, I18N.LOCALES, true)
	ok(n > 1000, "the keys found: " .. n)
	-- (3.0.0) the words that wait for their translation: tests/locale/waiting_words.lua says when that is allowed
	local waiting, missing, fails = {}, {}, {}
	for _, key in ipairs(WAITING) do waiting['"' .. key .. '"'] = true end
	for _, f in ipairs(all) do
		local key = f:match("^%a+: missing key (.*)$")
		if key and waiting[key] then missing[key] = (missing[key] or 0) + 1 else fails[#fails + 1] = f end
	end
	for _, key in ipairs(WAITING) do
		local many = missing['"' .. key .. '"']
		ok(many, "waits for no translation any more, take it off tests/locale/waiting_words.lua: " .. key)
		print(("locale: waits for its translation in %d of %d languages: %s"):format(many or 0, #I18N.LOCALES, key))
	end
	eq(#fails, 0, "the check's failures: " .. table.concat(fails, " | "):sub(1, 1500))
	for _, loc in ipairs(I18N.LOCALES) do ok(counts[loc] ~= nil, loc .. " checked") end
end)

-- where a word may wait for its translation: before version 3.0.0, and not on the way to main or to a release branch
local function mayWait(version, base)
	local major = tonumber(tostring(version):match("^(%d+)"))
	base = base or ""
	return major ~= nil and major < 3 and base ~= "main" and not base:find("^release/")
end

test("locale: no word waits for its translation in version 3.0.0, on main or on a release branch", function()
	eq(mayWait("2.9.5", "claude/300-base"), true, "the branch version 3 is built on")
	eq(mayWait("2.9.5", nil), true, "a run on a PC")
	eq(mayWait("2.9.5", "main"), false, "a pull request to main")
	eq(mayWait("2.9.5", "release/3.0.0"), false, "a pull request to a release branch")
	eq(mayWait("3.0.0", "claude/300-base"), false, "the release itself")
	eq(mayWait("3.0.1", nil), false, "after it")
	local toc = assert(io.open(ROOT .. "/Wuber/Wuber.toc", "rb"))
	local version = toc:read("*a"):match("## Version: ([%d%.]+)")
	toc:close()
	ok(version, "the version of the TOC")
	ok(#WAITING == 0 or mayWait(version, os.getenv("GITHUB_BASE_REF")),
		#WAITING .. " words still wait for their translation (tests/locale/waiting_words.lua)")
end)

test("locale: the check fails a missing key, an extra key, a changed place, a lost colour code, a web address and width, and allows 'free'", function()
	local keys = { { key = "Open", kind = "L" }, { key = "%s pays %d", kind = "Lf" }, { key = "|cff00ff00Ready|r", kind = "L" },
		{ key = "Fare", kind = "L" }, { key = "Pick a driver", kind = "L" } }
	local src = table.concat({
		"local _, W = ...",
		"W.LocalePacks = W.LocalePacks or {}",
		"W.LocalePacks.deDE = function(L)",
		'L["%s pays %d"] = "%d zahlt %s"',
		'L["|cff00ff00Ready|r"] = "Bereit"',
		'L["Fare"] = "Fahrpreis www.example.org"',
		'L["Pick a driver"] = "Wähle einen kostenlosen Fahrer"',
		'L["Gone"] = "Weg"',
		"end",
	}, "\n")
	local fails = I18N.checkFile("deDE", src, keys, {}, { widths = { ["Pick a driver"] = 10 } })
	local all = table.concat(fails, "\n")
	ok(all:find('missing key "Open"', 1, true), "missing key: " .. all)
	ok(all:find('extra key (not in the code): "Gone"', 1, true), "extra key")
	ok(all:find("format places differ", 1, true), "changed places")
	ok(all:find("colour codes differ", 1, true), "lost colour code")
	ok(all:find("banned word", 1, true), "web address")
	ok(not all:find("says free", 1, true), "free word is now allowed: " .. all)
	ok(all:find("too long for its place", 1, true), "width")
end)

test("locale: the check accepts numbered places in another order, and finds keys in W.L, W.LC, W.Lf and W.Plural", function()
	local fails = I18N.checkFile("deDE", table.concat({
		"local _, W = ...", "W.LocalePacks = W.LocalePacks or {}", "W.LocalePacks.deDE = function(L)",
		'L["%s pays %d"] = "%2$d zahlt %1$s"', "end" }, "\n"), { { key = "%s pays %d", kind = "Lf" } }, {}, {})
	eq(#fails, 0, "numbered places: " .. table.concat(fails, "; "))
	eq(I18N.keyKind('x = W.L['), "L", "W.L[")
	eq(I18N.keyKind('fs:SetText(L['), "L", "L[")
	eq(I18N.keyKind('W.Lf('), "Lf", "W.Lf(")
	eq(I18N.keyKind('W.LC('), "LC context", "W.LC( context")
	eq(I18N.keyKind('W.LC("menu", '), "LC", "W.LC text")
	eq(I18N.keyKind('W.Plural(n, '), "Plural one", "W.Plural one")
	eq(I18N.keyKind('W.Plural(n, "%d x", '), "Plural many", "W.Plural many")
	eq(I18N.keyKind('local CALL = '), nil, "not a key")
end)

test("locale: the lenient check (the suite's) lets a text not converted yet be missing, never a converted key", function()
	local keys = { { key = "Open", kind = "L" }, { key = "Later", kind = "pending", pending = true } }
	local src = table.concat({ "local _, W = ...", "W.LocalePacks = W.LocalePacks or {}", "W.LocalePacks.deDE = function(L)",
		'-- L["Gone"] = "Gone"', "end" }, "\n")
	local strict = table.concat(I18N.checkFile("deDE", src, keys, {}, {}), "\n")
	local lenient = table.concat(I18N.checkFile("deDE", src, keys, {}, { lenient = true }), "\n")
	ok(strict:find('missing key "Later"', 1, true) and strict:find("extra key", 1, true), "strict: " .. strict)
	ok(lenient:find('missing key "Open"', 1, true), "lenient still wants the converted key: " .. lenient)
	ok(not lenient:find("Later", 1, true) and not lenient:find("extra key", 1, true), "lenient: " .. lenient)
end)

test("locale: sync keeps a translator's note line above its entry", function()
	local src = table.concat({ "local _, W = ...", "W.LocalePacks = W.LocalePacks or {}", "W.LocalePacks.deDE = function(L)",
		'-- note: too long for the button? shorter: "Offen"', 'L["Open"] = "Geöffnet"',
		'-- note: not sure of the meaning', '-- L["Later"] = "Later"', "end" }, "\n")
	local old = I18N.parseFile(src)
	local out = I18N.render("deDE", { { key = "Open", file = "UI/A.lua" }, { key = "Later", file = "UI/A.lua" } }, {}, old)
	ok(out:find('%-%- note: too long for the button%? shorter: "Offen"\nL%["Open"%] = "Geöffnet"'), "note above a translated entry: " .. out)
	ok(out:find('%-%- note: not sure of the meaning\n%-%- L%["Later"%] = "Later"'), "note above an untranslated entry: " .. out)
	eq(I18N.parseFile(out).entries["Open"].value, "Geöffnet", "the entry still reads")
end)

test("locale: a percent sign in a plain text is not a format place (\"10% for\" is not \"% f\")", function()
	local function fails(kind, value)
		local src = table.concat({ "local _, W = ...", "W.LocalePacks = W.LocalePacks or {}", "W.LocalePacks.deDE = function(L)",
			'L["Add 10% for your Warlock"] = ' .. string.format("%q", value), "end" }, "\n")
		return table.concat(I18N.checkFile("deDE", src, { { key = "Add 10% for your Warlock", kind = kind } }, {}, {}), "; ")
	end
	eq(fails("L", "10 % mehr für deinen Hexenmeister"), "", "a plain label")
	eq(fails("pending", "Füge 10% hinzu"), "", "a text not converted yet")
	ok(fails("Lf", "Füge 10% hinzu %s") ~= "", "a format key still compares its places")
end)

test("locale: Russian's middle plural form is a key for the many form only", function()
	local _, byKey, few = I18N.allKeys(ROOT)
	local set = {}
	for _, k in ipairs(few) do set[k] = true end
	ok(set["plural few: needs %d clickers"], "the many form of the Clickers board's count has its few key")
	ok(not set["plural few: needs %d clicker"], "the one form has none")
	-- The console's summon count is wrapped by the driver-screen conversion (a later step); from then on it is held
	-- to the same rule.
	if byKey["%d summons"] then
		ok(set["plural few: %d summons"], "the many form of the console's summon count has its few key")
		ok(not set["plural few: %d summon"], "the one form has none")
	end
end)
