-- The language gate (Core/Locale.lua). From 2.5.0 all nine languages are switched on for players (W.Locale.ON): a
-- client in one of them reads its language from the first file on. A player who wants English saves that
-- (WuberDB.showEnglish: the Settings row "Show Wuber in English", or /wuber language off); it is read at ADDON_LOADED.
-- A language taken off W.Locale.ON (its line deleted: the fake game's opts.languageOff does exactly that) behaves as
-- before 2.5.0: English, no row, and the saved test switch (WuberDB.languageTest, /wuber language on) shows it for
-- testing. An English client, and one whose language has no file (itIT), read English and have no row. Also: W.Lf and
-- W.Plural never fall back quietly (tests/run.lua fails a test that leaves one in W.Locale.fallbacks), and the
-- English fallback in Core/Base.lua for a /reload without Core/Locale.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- a client whose game is in another language (the fake's GetLocale says so before Wuber loads).
-- o.saved: its saved settings; o.languageOn: the fake game's "as if switched on"; o.off: the language taken off the gate
local function client(locale, o)
	o = o or {}
	local w = T.newWorld()
	local c = w:addClient("Lockale", { spot = "Orgrimmar", class = "MAGE", money = 100000, saved = o.saved, languageOn = o.languageOn,
		languageOff = o.off, allowMissing = not T.HAVE_UI,
		prepare = locale and function(env) env.GetLocale = function() return locale end end or nil })
	T.settle(w)
	return c.W, w, c
end

local function german(L)
	L["Open"] = "Offen"
	L["%s is on the way"] = "%s ist unterwegs"
end

local function lastLine(c) return c.chatLines[#c.chatLines] or "" end

local NINE = { "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }
local ROW, ROW_DESC = "Show Wuber in English", "Wuber's own text in English instead of your game's language; a change takes effect after a /reload."

local function openSettings(c, w)
	c.W.UI.Toggle(true)
	w:advance(3)
	c.W.UI.OpenSettings()
	w:advance(1)
	return c.W.UI.settings
end

-- the row of the search index whose label is this text
local function indexed(st, label)
	for _, e in ipairs(st.index) do
		if e.label == label then return e end
	end
end

test("language gate: all nine languages are switched on for players, each on a line of its own", function()
	local W, w = client(nil)
	local n = 0
	for _ in pairs(W.Locale.ON) do n = n + 1 end
	eq(n, #NINE, "nine languages")
	local src = assert(T.readFile(T.dir .. "/../Wuber/Core/Locale.lua"))
	for _, loc in ipairs(NINE) do
		eq(W.Locale.ON[loc], true, loc .. " is on")
		ok(W.Locale.LANGUAGES[loc], loc .. " is a language Wuber ships")
		ok(src:find("\n\t" .. loc .. " = true, %-%- [^\n]+\n"), loc .. " has a line of its own with a comment (delete it to take the language off)")
	end
	T.clean(w)
end)

test("language gate: a German client reads German from the first file on", function()
	local W, w = client("deDE")
	eq(W.Locale.Client(), "deDE", "the client's language")
	eq(W.Locale.Offered(), true, "German is a language Wuber shows to players")
	eq(W.Locale.Wanted(nil), "deDE", "wanted while the files load, before any saved setting")
	eq(W.Locale.Code(), "deDE", "the shown language")
	eq(W.Locale.Active(), true, "a translated client")
	eq(W.Locale.font, nil, "German draws in Wuber's own font")
	eq(W.L["Open"], "Offen", "a label, from Locales/deDE.lua")
	ok(W.L["Settings"] ~= "Settings", "another label is German: " .. W.L["Settings"])
	eq(W.db.showEnglish, nil, "nobody chose English")
	eq(W.db.languageTest, nil, "the test switch is off")
	ok(W.Locale.Packs().deDE ~= nil, "the German pack is kept")
	local Rows = W.Mod("UI.Settings.Rows")
	eq(Rows.KEYWORDS["Check my game"], nil, "a table of words kept from load time is German (no English label)")
	ok(Rows.KEYWORDS[W.L["Check my game"]] ~= nil, "under its German label")
	T.clean(w)
end)

test("language gate: what Wuber wants to show: the gate, the saved choice of English, the saved test switch", function()
	local W, w = client("deDE")
	eq(W.Locale.Wanted({}), "deDE", "German, switched on for players")
	eq(W.Locale.Wanted({ showEnglish = true }), "enUS", "the player's choice of English")
	eq(W.Locale.Wanted({ showEnglish = false }), "deDE", "only true is a choice")
	eq(W.Locale.Wanted({ showEnglish = true, languageTest = true }), "enUS", "the test switch does not undo the player's choice")
	W.Locale.ON.deDE = nil -- (German taken off)
	eq(W.Locale.Offered(), false, "off the gate: not offered")
	eq(W.Locale.Wanted(nil), "enUS", "off the gate: English")
	eq(W.Locale.Wanted({}), "enUS", "off the gate, nothing saved")
	eq(W.Locale.Wanted({ languageTest = true }), "deDE", "off the gate: the test switch shows it")
	W.Locale.ON.deDE = true
	local Wen, w2 = client(nil)
	eq(Wen.Locale.Offered(), false, "an English client is offered nothing")
	eq(Wen.Locale.Wanted({ languageTest = true }), "enUS", "an English client stays English with the test switch on")
	eq(Wen.Locale.Wanted({ showEnglish = true }), "enUS", "and with the choice of English")
	T.clean(w)
	T.clean(w2)
end)

test("language gate: a German client that saved Show Wuber in English reads English after the saved setting is read", function()
	local W, w = client("deDE", { saved = { Wuber = { showEnglish = true } } })
	eq(W.db.showEnglish, true, "the choice is kept")
	eq(W.Locale.Client(), "deDE", "still a German client")
	eq(W.Locale.Wanted(nil), "deDE", "while the files load nothing is known of the choice: German")
	eq(W.Locale.Wanted(W.db), "enUS", "with the saved settings: English")
	eq(W.Locale.Code(), "enUS", "English after ADDON_LOADED")
	eq(W.Locale.Active(), false, "not a translated client now")
	eq(W.L["Open"], "Open", "a label")
	eq(W.Lf("%s is on the way", "Bob"), "Bob is on the way", "a format key")
	eq(W.Plural(2, "%d ride", "%d rides"), "2 rides", "a plural")
	eq(W.Locale.font, nil, "Wuber's own font")
	eq(W.Locale.Offered(), true, "the choice stays offered: it is the way back")
	-- tables of words filled while the files loaded (in German) were filled again in English (W.LWords)
	local Rows = W.Mod("UI.Settings.Rows")
	eq(Rows.KEYWORDS["Check my game"], "test diagnose problems broken", "the search words table")
	eq(Rows.NOTES.replyNote, "Wuber won't whisper the same person twice in an hour, and never in combat, in a raid, in an instance or during a ride.", "the notes table")
	eq(Rows.LISTWORDS.noteName, "Note for riders", "the driver list words")
	T.clean(w)
end)

test("language gate: Show Wuber in English read by hand: the words and the tables of words change, and back", function()
	local W, w = client("deDE")
	local runs = 0
	local WORDS = W.LWords(function() runs = runs + 1 return { open = W.L["Open"] } end)
	eq(WORDS.open, "Offen", "German first")
	W.Locale.Saved({ showEnglish = true })
	eq(W.Locale.Code(), "enUS", "English")
	eq(W.L["Open"], "Open", "an English label")
	eq(WORDS.open, "Open", "the same table reads English")
	eq(runs, 2, "the build ran again")
	eq(W.Locale.Packs().deDE, nil, "the German pack is let go")
	W.Locale.Saved({})
	eq(W.Locale.Code(), "enUS", "the choice taken away: German comes back only with a /reload (the pack is gone)")
	W.Locale.Use("deDE", german) -- (a /reload brings the pack back)
	W.Locale.Use("enUS")
	W.Locale.Saved({})
	eq(W.Locale.Code(), "deDE", "German again")
	eq(WORDS.open, "Offen", "and the table with it")
	T.clean(w)
end)

test("language gate: a Russian or Korean client that chose English keeps the client's font for it", function()
	local W, w = client("ruRU", { saved = { Wuber = { showEnglish = true } } })
	eq(W.Locale.Code(), "enUS", "ruRU: English words")
	eq(W.L["Open"], "Open", "ruRU: a label")
	eq(W.Locale.font, "Fonts\\ARIALN.TTF", "ruRU: the font chosen at load stays the client's (it has Latin letters too)")
	eq(W.Theme.FONT, W.Locale.font, "ruRU: the theme draws with it")
	local Wko, w2, cko = client("koKR", { saved = { Wuber = { showEnglish = true } } })
	eq(Wko.Locale.Code(), "enUS", "koKR: English words")
	ok(type(cko.env.STANDARD_TEXT_FONT) == "string", "the fake client names its standard font")
	eq(Wko.Locale.font, cko.env.STANDARD_TEXT_FONT, "koKR: the font chosen at load stays the client's standard font")
	eq(Wko.Theme.FONT, Wko.Locale.font, "koKR: the theme draws with it")
	local Wru, w3 = client("ruRU")
	eq(Wru.Locale.Code(), "ruRU", "a Russian client reads Russian")
	eq(Wru.Locale.font, "Fonts\\ARIALN.TTF", "in the client's font")
	T.clean(w)
	T.clean(w2)
	T.clean(w3)
end)

test("language gate: a language taken off the gate reads English as before, and the test switch still shows it", function()
	local W, w = client("deDE", { off = "deDE" })
	eq(W.Locale.ON.deDE, nil, "German is off")
	for _, loc in ipairs(NINE) do
		if loc ~= "deDE" then eq(W.Locale.ON[loc], true, loc .. " stays on") end
	end
	eq(W.Locale.Client(), "deDE", "the client's language")
	eq(W.Locale.Offered(), false, "not offered")
	eq(W.Locale.Code(), "enUS", "the shown language")
	eq(W.Locale.Active(), false, "the gate is shut for German")
	eq(W.Locale.font, nil, "Inter stays the font")
	eq(W.L["Open"], "Open", "Locales/deDE.lua translates it, the gate keeps the English")
	eq(W.Lf("%s is on the way", "Bob"), "Bob is on the way", "a format key")
	eq(W.Locale.Packs().deDE, nil, "the German pack is let go once the saved switch was read off")
	eq(W.db.languageTest, nil, "the test switch is off by default")
	-- the saved test switch, read at ADDON_LOADED, turns the client's pack on and off
	W.Locale.Use("deDE", german) -- (the pack the German language file leaves)
	W.Locale.Use("enUS")
	W.Locale.Saved({ languageTest = true })
	eq(W.Locale.Code(), "deDE", "the switch shows German")
	eq(W.L["Open"], "Offen", "a German label")
	eq(W.Lf("%s is on the way", "Bob"), "Bob ist unterwegs", "a German format key")
	W.Locale.Saved({})
	eq(W.Locale.Code(), "enUS", "switch off: English")
	eq(W.L["Open"], "Open", "English again")
	-- the player's choice of English means nothing for a language that is off
	W.Locale.Saved({ showEnglish = true, languageTest = true })
	eq(W.Locale.Code(), "enUS", "the pack was let go: German only after a /reload")
	eq(W.Locale.Wanted({ showEnglish = true, languageTest = true }), "deDE", "the test switch alone decides")
	local Wsw, w2 = client("deDE", { off = "deDE", saved = { Wuber = { languageTest = true } } })
	eq(Wsw.db.languageTest, true, "the switch is kept")
	eq(Wsw.Locale.Code(), "deDE", "the saved test switch, read at ADDON_LOADED")
	eq(Wsw.L["Open"], "Offen", "German words after ADDON_LOADED, from Locales/deDE.lua")
	eq(Wsw.Locale.font, nil, "a font chosen at load stays Inter (only W.Locale.ON changes it)")
	local Wfr, w3 = client("frFR", { off = "deDE" })
	eq(Wfr.Locale.Code(), "frFR", "a French client is not touched by German going off")
	T.clean(w)
	T.clean(w2)
	T.clean(w3)
end)

test("language gate: the fake game's languageOn client wants its language from the first file on, off the gate too", function()
	local W, w = client("deDE", { off = "deDE", languageOn = true })
	eq(W.Locale.ON.deDE, nil, "German is off the gate")
	eq(W.Locale.Wanted(nil), "deDE", "wanted at load, before saved settings")
	eq(W.Locale.Code(), "deDE", "German from the first file on")
	eq(W.L["Open"], "Offen", "the German word")
	local Wen, w2 = client(nil, { languageOn = true })
	eq(Wen.Locale.Wanted(nil), "enUS", "an English client stays English")
	T.clean(w)
	T.clean(w2)
end)

test("language gate: /wuber language off and on save and clear Show Wuber in English, and say what happens", function()
	local W, w, c = client("deDE")
	local function said(key, what)
		local want = W.Lf(key, "German", "deDE")
		ok(lastLine(c):find(want, 1, true), what .. ": " .. lastLine(c))
		return want
	end
	W.SlashCommand("language")
	local line = said("Wuber shows %s (%s). /wuber language off shows English instead, after a /reload.", "status")
	ok(line ~= "Wuber shows German (deDE). /wuber language off shows English instead, after a /reload.", "the reply is in German: " .. line)
	eq(W.db.showEnglish, nil, "asking changes nothing")
	W.SlashCommand("language off")
	eq(W.db.showEnglish, true, "off: the choice of English is saved")
	eq(W.db.languageTest, nil, "the test switch is not used for a language that is on")
	eq(W.Locale.Code(), "deDE", "nothing changes half-way: German until the /reload")
	said("Wuber shows English after a /reload. /wuber language on keeps %s (%s).", "off")
	W.SlashCommand("language on")
	eq(W.db.showEnglish, nil, "on: the choice is cleared")
	eq(W.Locale.Code(), "deDE", "German")
	said("Wuber shows %s (%s). /wuber language off shows English instead, after a /reload.", "on again")
	T.clean(w)
	-- after the /reload: the same client with the choice saved
	local W2, w2, c2 = client("deDE", { saved = { Wuber = { showEnglish = true } } })
	W2.SlashCommand("language")
	ok(lastLine(c2):find("Wuber shows English, as you chose. /wuber language on goes back to German (deDE), after a /reload.", 1, true), "status in English: " .. lastLine(c2))
	W2.SlashCommand("language on")
	eq(W2.db.showEnglish, nil, "on: the choice is cleared")
	eq(W2.Locale.Code(), "enUS", "English until the /reload")
	ok(lastLine(c2):find("Wuber shows German (deDE) after a /reload. /wuber language off keeps English.", 1, true), "on: " .. lastLine(c2))
	W2.SlashCommand("language off")
	eq(W2.db.showEnglish, true, "off again")
	ok(lastLine(c2):find("Wuber shows English, as you chose.", 1, true), "off again: " .. lastLine(c2))
	local Wen, w3, cen = client(nil)
	Wen.SlashCommand("language off")
	ok(lastLine(cen):find("The game client is in English: Wuber shows English.", 1, true), "English client: " .. lastLine(cen))
	eq(Wen.db.showEnglish, nil, "an English client saves no choice")
	eq(Wen.Locale.Code(), "enUS", "an English client stays English")
	T.clean(w2)
	T.clean(w3)
end)

test("language gate: /wuber language on and off stay the test switch for a language that is off the gate", function()
	local W, w, c = client("deDE", { off = "deDE" })
	W.SlashCommand("language")
	ok(lastLine(c):find("Wuber shows English: German (deDE) is not switched on yet", 1, true), "status: " .. lastLine(c))
	W.SlashCommand("language on")
	eq(W.db.languageTest, true, "switch on")
	eq(W.db.showEnglish, nil, "no choice of English is saved")
	ok(lastLine(c):find("Language test on: Wuber shows German (deDE) after a /reload.", 1, true), "on, the pack was let go: " .. lastLine(c))
	W.Locale.Use("deDE", german)
	W.SlashCommand("language")
	ok(lastLine(c):find("Language test on: Wuber shows German (deDE). /wuber language off goes back to English.", 1, true),
		"on, with the pack: " .. lastLine(c))
	W.SlashCommand("language off")
	eq(W.db.languageTest, nil, "switch off")
	eq(W.db.showEnglish, nil, "still no choice of English")
	eq(W.Locale.Code(), "enUS", "English at once")
	eq(W.L["Open"], "Open", "English words")
	T.clean(w)
end)

test("language gate: Settings has the row Show Wuber in English on a German client, in German and in English", function()
	local W, w, c = client("deDE")
	local st = openSettings(c, w)
	local sw = st.controls.showEnglish
	ok(sw, "the switch is built")
	eq(sw.on, false, "off: Wuber shows German")
	local e = indexed(st, W.L[ROW])
	ok(e, "the row is in the search index under its German label")
	ok(W.L[ROW] ~= ROW and W.L[ROW_DESC] ~= ROW_DESC, "label and description are translated")
	eq(e.desc, W.L[ROW_DESC], "its description")
	ok(e.desc:find("/reload", 1, true), "the description says /reload")
	ok(W.Mod("UI.Settings.Rows").KEYWORDS[W.L[ROW]], "it has search words")
	sw.put(true)
	eq(W.db.showEnglish, true, "switching it on saves the choice")
	eq(W.Locale.Code(), "deDE", "the words change after a /reload, not half-way")
	sw.put(false)
	eq(W.db.showEnglish, nil, "switching it off clears the choice")
	T.clean(w)
	-- the same client after it chose English: the row is there, in English, and on
	local W2, w2, c2 = client("deDE", { saved = { Wuber = { showEnglish = true } } })
	local st2 = openSettings(c2, w2)
	ok(st2.controls.showEnglish, "the switch is built while Wuber shows English")
	eq(st2.controls.showEnglish.on, true, "on")
	local e2 = indexed(st2, ROW)
	ok(e2, "the row is in the search index under its English label")
	eq(e2.desc, ROW_DESC, "the English description")
	ok(e2.frame ~= nil, "the row is built")
	T.clean(w2)
end)

test("language gate: an English client, an Italian one and a language off the gate have no such row", function()
	for _, case in ipairs({ { nil, nil, "English" }, { "enGB", nil, "British English" }, { "itIT", nil, "Italian (no language file)" }, { "deDE", "deDE", "German off the gate" } }) do
		local W, w, c = client(case[1], { off = case[2], saved = { Wuber = { showEnglish = true } } })
		local what = case[3]
		eq(W.Locale.Code(), "enUS", what .. ": reads English")
		eq(W.Locale.Offered(), false, what .. ": not offered")
		eq(W.L["Open"], "Open", what .. ": a label")
		local st = openSettings(c, w)
		eq(st.controls.showEnglish, nil, what .. ": no switch")
		eq(indexed(st, ROW), nil, what .. ": no row in the search index")
		eq(#c:findText(ROW, false, true), 0, what .. ": the words are nowhere on the screen")
		T.clean(w)
	end
end)

test("language gate: an Italian client reads English (Wuber has no Italian)", function()
	local W, w = client("itIT")
	eq(W.Locale.Client(), "itIT", "the client's language")
	eq(W.Locale.ON.itIT, nil, "not a language Wuber ships")
	eq(W.Locale.Wanted({ languageTest = true }), "itIT", "the test switch asks for it")
	W.Locale.Saved({ languageTest = true })
	eq(W.Locale.Code(), "enUS", "but there is no pack: English")
	eq(W.Lf("%s is on the way", "Bob"), "Bob is on the way", "a format key")
	eq(W.Locale.font, nil, "Wuber's own font")
	T.clean(w)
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
