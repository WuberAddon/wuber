-- The language gate (Core/Locale.lua): every client reads English until its language is switched on for players
-- (W.Locale.ON, empty until 2.5.0), so a hotfix cut from main ships no half-translated screens. The saved test
-- switch (WuberDB.languageTest, /wuber language on) shows the client's own language for testing. Also: W.Lf and
-- W.Plural never fall back quietly (tests/run.lua fails a test that leaves one in W.Locale.fallbacks), and the
-- English fallback in Core/Base.lua for a /reload without Core/Locale.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- a client whose game is in another language (the fake's GetLocale says so before Wuber loads)
local function client(locale, saved, languageOn)
	local w = T.newWorld()
	local c = w:addClient("Lockale", { spot = "Orgrimmar", class = "MAGE", saved = saved, languageOn = languageOn,
		prepare = locale and function(env) env.GetLocale = function() return locale end end or nil })
	return c.W, w, c
end

local function german(L)
	L["Open"] = "Offen"
	L["%s is on the way"] = "%s ist unterwegs"
end

local function lastLine(c) return c.chatLines[#c.chatLines] or "" end

test("language gate: a German client reads English while German is not switched on for players", function()
	local W, w = client("deDE")
	eq(next(W.Locale.ON), nil, "no language is switched on for players before 2.5.0")
	eq(W.Locale.Client(), "deDE", "the client's language")
	eq(W.Locale.Code(), "enUS", "the shown language")
	eq(W.Locale.Active(), false, "the gate is shut")
	eq(W.Locale.font, nil, "Inter stays the font")
	eq(W.L["Open"], "Open", "a label")
	eq(W.Lf("%s is on the way", "Bob"), "Bob is on the way", "a format key")
	eq(W.db.languageTest, nil, "the test switch is off by default")
	T.clean(w)
end)

test("language gate: only a switched-on language or the saved test switch shows the client's language", function()
	local W, w = client("deDE")
	eq(W.Locale.Wanted(nil), "enUS", "no saved settings")
	eq(W.Locale.Wanted({}), "enUS", "test switch off")
	eq(W.Locale.Wanted({ languageTest = true }), "deDE", "test switch on")
	W.Locale.ON.deDE = true
	eq(W.Locale.Wanted({}), "deDE", "German switched on for players")
	W.Locale.ON.deDE = nil
	local Wen, w2 = client(nil)
	eq(Wen.Locale.Wanted({ languageTest = true }), "enUS", "an English client stays English with the switch on")
	T.clean(w)
	T.clean(w2)
end)

test("language gate: the saved test switch, read at ADDON_LOADED, turns the client's pack on and off", function()
	local W, w = client("deDE")
	W.Locale.Use("deDE", german) -- (the pack the German language file leaves)
	W.Locale.Use("enUS")
	eq(W.L["Open"], "Open", "English first")
	W.Locale.Saved({ languageTest = true })
	eq(W.Locale.Code(), "deDE", "the switch shows German")
	eq(W.L["Open"], "Offen", "a German label")
	eq(W.Lf("%s is on the way", "Bob"), "Bob ist unterwegs", "a German format key")
	W.Locale.Saved({})
	eq(W.Locale.Code(), "enUS", "switch off: English")
	eq(W.L["Open"], "Open", "English again")
	T.clean(w)
end)

test("language gate: a German client loaded with the test switch saved on asks for German at ADDON_LOADED", function()
	local W, w = client("deDE", { Wuber = { languageTest = true } })
	eq(W.db.languageTest, true, "the switch is kept")
	eq(W.Locale.Wanted(W.db), "deDE", "German is wanted")
	eq(W.L["Open"], "Offen", "the German pack from Locales/deDE.lua")
	T.clean(w)
end)

test("language gate: the fake game's languageOn client wants its language from the first file on", function()
	local W, w = client("deDE", nil, true)
	eq(W.Locale.Wanted(nil), "deDE", "wanted at load, before saved settings")
	eq(next(W.Locale.ON), nil, "still no language switched on for players")
	local Wen, w2 = client(nil, nil, true)
	eq(Wen.Locale.Wanted(nil), "enUS", "an English client stays English")
	T.clean(w)
	T.clean(w2)
end)

test("language gate: with the language files in, a German client still reads English until German is switched on", function()
	local W, w = client("deDE")
	eq(W.Locale.Code(), "enUS", "the gate is shut")
	eq(W.L["Open"], "Open", "Locales/deDE.lua translates it, the gate keeps the English")
	eq(W.Locale.Packs().deDE, nil, "the German pack is let go once the saved switch was read off")
	local Won, w2 = client("deDE", nil, true)
	eq(Won.Locale.Code(), "deDE", "languageOn: German from the first file on")
	eq(Won.L["Open"], "Offen", "the German word")
	local Wsw, w3 = client("deDE", { Wuber = { languageTest = true } })
	eq(Wsw.Locale.Code(), "deDE", "the saved test switch, read at ADDON_LOADED")
	eq(Wsw.L["Open"], "Offen", "German words after ADDON_LOADED")
	eq(Wsw.Locale.font, nil, "a font chosen at load stays Inter (only W.Locale.ON changes it)")
	T.clean(w)
	T.clean(w2)
	T.clean(w3)
end)

test("language gate: /wuber language on and off set the saved switch and say what Wuber shows", function()
	local W, w, c = client("deDE")
	W.SlashCommand("language")
	ok(lastLine(c):find("Wuber shows English: German (deDE) is not switched on yet", 1, true), "status: " .. lastLine(c))
	W.SlashCommand("language on")
	eq(W.db.languageTest, true, "switch on")
	ok(lastLine(c):find("Language test on: Wuber shows German (deDE) after a /reload.", 1, true), "on, the pack was let go: " .. lastLine(c))
	W.Locale.Use("deDE", german)
	W.SlashCommand("language")
	ok(lastLine(c):find("Language test on: Wuber shows German (deDE). /wuber language off goes back to English.", 1, true),
		"on, with the pack: " .. lastLine(c))
	W.SlashCommand("language off")
	eq(W.db.languageTest, nil, "switch off")
	eq(W.Locale.Code(), "enUS", "English at once")
	eq(W.L["Open"], "Open", "English words")
	local Wen, w2, cen = client(nil)
	Wen.SlashCommand("language on")
	ok(lastLine(cen):find("The game client is in English: Wuber shows English.", 1, true), "English client: " .. lastLine(cen))
	eq(Wen.Locale.Code(), "enUS", "an English client stays English")
	T.clean(w)
	T.clean(w2)
end)

test("language gate: W.Lf and W.Plural note every fallback (the suite fails a test that leaves one)", function()
	local W, w = client(nil)
	eq(#W.Locale.fallbacks, 0, "none at login")
	eq(W.Lf("%s is on the way", "Bob"), "Bob is on the way", "a format key that fits")
	eq(W.Plural(2, "%d ride", "%d rides"), "2 rides", "a plural that fits")
	eq(#W.Locale.fallbacks, 0, "no fallback for texts that fit")
	eq(W.Lf("%d of %d rides", 1), "%d of %d rides", "a missing argument: the bare key")
	eq(W.Plural(3, "%d ride for %s", "%d rides for %s"), "%d rides for %s", "a plural with a missing argument")
	eq(#W.Locale.fallbacks, 2, "both noted")
	eq(W.Locale.fallbacks[1], "%d of %d rides", "the W.Lf key")
	eq(W.Locale.fallbacks[2], "%d rides for %s", "the plural key")
	W.Locale.fallbacks = {} -- (on purpose: this test broke them)
	T.clean(w)
end)

test("language gate: Core/Base.lua's English fallback when Core/Locale.lua did not load", function()
	-- the fallback lines of Core/Base.lua, run on an addon table with no W.L (a /reload after an update)
	local src = assert(T.readFile(T.dir .. "/../Wuber/Core/Base.lua"))
	local block = src:match("\n(if not W%.L then.-\nend)\n")
	ok(block, "Core/Base.lua has the fallback block")
	local W = {}
	assert(loadstring("local W = ...\n" .. block))(W)
	eq(W.L["Open"], "Open", "a label reads its key")
	eq(W.LC("menu", "Open"), "Open", "a context key reads its text")
	eq(W.Lf("%s is on the way", "Bob"), "Bob is on the way", "a format key is filled")
	eq(W.Lf("%d of %d", 1), "%d of %d", "a format key that cannot be filled shows itself, no error")
	eq(W.Plural(1, "%d ride", "%d rides"), "1 ride", "plural one")
	eq(W.Plural(4, "%d ride", "%d rides"), "4 rides", "plural many")
end)
