-- Wave 3 tests of the Settings screen (Wuber/UI/Settings/Rows, Pages, Find, Panel): (1) the tables of words these files
-- keep from load time (NOTES, KEYWORDS, SENDING, LISTWORDS, HELP, SECTIONS, HINTS) follow the language when it changes
-- after the files have loaded (W.LWords); (2) sentences, counts and the keys that had two meanings read the client's
-- language with their values filled in, and an English client reads the exact old English.
-- A made-up German pack marks each translated key with "[de] ". Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local ROOT = T.dir .. "/.."
local MARK = "[de] "

-- the made-up German: every key the code reads (as the translation tool finds them)
local packText
local function packSource()
	if packText then return packText end
	local lib = assert(loadfile(ROOT .. "/tools/i18n/i18n.lua"))("--lib")
	local lines, seen = { "", "W.LocalePacks.deDE = function(L)" }, {}
	for _, k in ipairs(lib.codeKeys(ROOT)) do
		if not seen[k.key] then
			seen[k.key] = true
			lines[#lines + 1] = "\tL[" .. lib.quote(k.key) .. "] = " .. lib.quote(MARK .. k.key)
		end
	end
	lines[#lines + 1] = "end"
	lines[#lines + 1] = ""
	packText = table.concat(lines, "\n")
	return packText
end

-- a German client. gateOn: switched on for players from the first file on; otherwise German is taken off the gate
-- (languageOff: English while the files load) and the saved test switch (languageTest) turns German on at ADDON_LOADED
local function germanClient(w, gateOn)
	local c = w:addClient(T.TESTCHAR, { spot = "Orgrimmar", class = "MAGE", money = 100000, locale = "deDE",
		languageOn = gateOn or nil,
		languageOff = (not gateOn) and "deDE" or nil,
		saved = (not gateOn) and { Wuber = { languageTest = true } } or nil,
		allowMissing = not T.HAVE_UI,
		rewrite = function(addon, file, text)
			if addon == "Wuber" and file:gsub("\\", "/") == "Locales/deDE.lua" then return text .. packSource() end
			return nil
		end })
	T.settle(w)
	eq(c.W.Locale.Code(), "deDE", "the client plays in German")
	return c
end

local function openSettings(r, w)
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.OpenSettings()
	w:advance(1)
	return r.W.UI.settings, r.W.Mod("UI.Settings.Rows"), r.W.Mod("UI.Settings.Find"), r.W.Mod("UI.Settings.Pages")
end

local function wordsOf(r)
	local Rows, Find, Pages = r.W.Mod("UI.Settings.Rows"), r.W.Mod("UI.Settings.Find"), r.W.Mod("UI.Settings.Pages")
	return {
		listNote = Rows.LISTWORDS.noteName, why = Rows.LISTWORDS.noteWhy.digits, notes = Rows.NOTES.replyNote,
		sending = Rows.SENDING.title, kw = Rows.KEYWORDS[Rows.SENDING.title],
		helpTitle = r.W.UI.HELP_TITLE, help1 = r.W.UI.HELP[1].text, helpFoot = r.W.UI.HELP_FOOTER,
		section = Pages.SECTIONS[1][2], sectionTip = Pages.SECTIONS[5][3], hint = Find.HINTS[3],
	}
end

local ENGLISH = {
	listNote = "Note for riders", why = "it has a long number in it",
	notes = "Wuber won't whisper the same person twice in an hour, and never in combat, in a raid, in an instance or during a ride.",
	sending = "What Wuber sends",
	kw = "privacy limits limit hidden messages message whispers sending sent spam rate how many often chat addon thank thanks",
	helpTitle = "How Wuber finds drivers",
	help1 = "Wuber is a radio network. Drivers call out; every Wuber on your realm hears them.",
	helpFoot = "Nothing here is shared outside the game, and Wuber never sends anything in chat without your click, except the short auto-reply to riders who ask in public and the Messages lines you switch on (Settings can turn the auto-reply off).",
	section = "Riding", sectionTip = "Size, wide pages, position, tips, updates and Check my game.", hint = "Search settings",
}

local function expect(got, german, what)
	for k, english in pairs(ENGLISH) do
		eq(got[k], german and (MARK .. english) or english, what .. ": " .. k)
	end
end

-- FAILS on the old code: the tables took English while the files loaded and kept it
test("locale k3 settings: loaded in English, then German from the saved test switch: the tables of words are German, and back", function()
	local w = T.newWorld()
	local c = germanClient(w, false)
	c.W.Locale.Use("deDE")
	expect(wordsOf(c), true, "after the switch")
	c.W.Locale.Use("enUS")
	expect(wordsOf(c), false, "back to English")
	c.W.Locale.Use("deDE")
	expect(wordsOf(c), true, "German again")
	T.clean(w)
end)

-- FAILS on the old code: the tables took German while the files loaded and kept it
test("locale k3 settings: loaded in German, then English: the same tables are English", function()
	local w = T.newWorld()
	local c = germanClient(w, true)
	expect(wordsOf(c), true, "at load")
	c.W.Locale.Use("enUS")
	expect(wordsOf(c), false, "English")
	T.clean(w)
end)

test("locale k3 settings: the keywords table keeps its own words under the translated labels after a switch", function()
	local w = T.newWorld()
	local c = germanClient(w, false)
	local Rows = c.W.Mod("UI.Settings.Rows")
	c.W.Locale.Use("deDE")
	eq(Rows.KEYWORDS[MARK .. "Check my game"], MARK .. "test diagnose problems broken", "German label, German words")
	eq(Rows.KEYWORDS["Check my game"], nil, "the English label is gone")
	c.W.Locale.Use("enUS")
	eq(Rows.KEYWORDS["Check my game"], "test diagnose problems broken", "English label again")
	T.clean(w)
end)

test("locale k3 settings: the help page and the search hint show the language after the switch", function()
	local w = T.newWorld()
	local c = germanClient(w, false)
	c.W.Locale.Use("deDE")
	local st = openSettings(c, w)
	c.W.UI.OpenHelp()
	w:advance(1)
	ok(#c:findText(MARK .. "How Wuber finds drivers", false, true) > 0, "the help title is German (" .. table.concat(c:visibleTexts(), " | ") .. ")")
	T.clean(w)
end)

-- keys with the places filled in, on a German client: one line per file
test("locale k3 settings: sentences, plurals and the keys with two meanings are German with their values", function()
	local w = T.newWorld()
	local r = germanClient(w, true)
	local st, Rows, Find, Pages = openSettings(r, w)
	-- Find: the section lines
	-- each switch has its own on/off key (W.LC("map pins", "on")), so a language can make the word agree with the switch's name
	eq(Find.summary("map"), "[de] Map pins [de] map pins: on · minimap [de] minimap: on", "Find: map line")
	eq(Find.summary("driving"), "[de] Badge: [de] none · advert [de] advert: on", "Find: driving line")
	r.W.Theme.FxLevel = function() return "off" end
	eq(Find.summary("sound"), "[de] Sound [de] on · effects [de] effects level: off · badges [de] badges: on", "Find: the effects level 'off' has its own key")
	r.W.Advanced = function() return true end
	r.W.db.fold = { narrow = true }
	ok(Find.summary("window"):find("^%[de%] Size %d+%% · wide pages %[de%] wide pages: off$"), "Find: wide pages 'off' has its own key (" .. Find.summary("window") .. ")")
	r.W.Advanced = nil
	-- Rows: the reset toast (plural), the About line
	Rows.resetDone(2, function() end, "same")
	w:advance(1)
	ok(#r:findText("[de] 2 settings reset.", false, true) > 0, "Rows: the reset toast (plural)")
	eq(Rows.aboutText(), "[de] Wuber " .. tostring(r.W.VERSION or "") .. " · summons on demand · no website, no server.\n/wuber opens this app.", "Rows: the footer")
	-- Pages
	eq(Pages.timeFormat(25000), "[de] 3g / hour", "Pages: gold an hour")
	r.W.PioneerNames = function() return { drivers = { "Ann", "Bob" }, riders = { "Cy" } } end
	local credits = Pages.creditsText()
	ok(credits and credits:find("[de] Drivers: Ann, Bob", 1, true) and credits:find("[de] Riders: Cy", 1, true), "Pages: credits")
	-- Panel: the hidden drivers, the key of the big button (its own key, not the word On)
	r.W.db.hidden = { a = true, b = true }
	Rows.btn().key = "F5"
	r.W.UI.UpdateSettings()
	eq(st.hiddenRow:GetParent().desc:GetText(), "[de] 2 drivers are hidden.", "Panel: hidden drivers (plural)")
	eq(st.keyRow.desc:GetText(), "[de] key: On F5", "Panel: the key of the big button has its own key")
	r.W.db.hidden = { a = true }
	r.W.UI.UpdateSettings()
	eq(st.hiddenRow:GetParent().desc:GetText(), "[de] 1 driver is hidden.", "Panel: hidden drivers (one)")
	T.clean(w)
end)

-- the exact old English, byte for byte
test("locale k3 settings: an English client reads the old English (summary lines, toast, key row, tables)", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local st, Rows, Find, Pages = openSettings(r, w)
	expect(wordsOf(r), false, "English client")
	eq(Find.summary("map"), "Map pins on · minimap on", "map line")
	eq(Find.summary("driving"), "Badge: none · advert on", "driving line")
	r.W.Theme.FxLevel = function() return "off" end
	eq(Find.summary("sound"), "Sound on · effects off · badges on", "sound line")
	r.W.Advanced = function() return true end
	r.W.db.fold = { narrow = true }
	ok(Find.summary("window"):find("^Size %d+%% · wide pages off$"), "window line (" .. Find.summary("window") .. ")")
	r.W.Advanced = nil
	Rows.resetDone(2, function() end, "same")
	w:advance(1)
	ok(#r:findText("2 settings reset.", false, true) > 0, "reset toast")
	eq(Pages.timeFormat(25000), "3g / hour", "gold an hour")
	Rows.btn().key = "F5"
	r.W.UI.UpdateSettings()
	eq(st.keyRow.desc:GetText(), "On F5", "the key row")
	T.clean(w)
end)
