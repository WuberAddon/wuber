-- Tests of the Settings screen (Wuber/UI/Settings/*.lua) in another language: its labels, tips and the sentences with
-- numbers go through the localisation framework (Core/Locale.lua), so a client whose language has a translation reads it on
-- screen, the search finds a row by the words of that language, and an English client reads the English byte for byte.
-- A made-up German pack marks each translated key with "[de] ", so the test sees which words came through W.L / W.Lf /
-- W.Plural. The client reads German from the start (harness option locale) and the pack is put into Locales/deDE.lua as the
-- client loads it (harness option rewrite), so words set when the screen is built are covered as in the game.
-- Loaded by tests/run.lua (every folder of tests/ is found by name) with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- the keys this test reads, each shown as "[de] <English>" (the search words of one row are German words instead)
local KEYS = {
	"on", "off", "auto", "none", "full",
	-- Rows
	"Wuber %s · summons on demand · no website, no server.\n/wuber opens this app.",
	"All %d checks passed. Your game runs Wuber fully.", "%d passed, %d not working (Wuber works around them)",
	"%d setting reset.", "%d settings reset.",
	"Show sellers heard in chat (preview)", "Settings", "Riding",
	-- Find
	"Map pins %s · minimap %s", "Size %d%%", "Size %d%% · wide pages %s", "matches: %s",
	-- Pages
	"%dg / hour", "Drivers: %s", "Riders: %s",
	-- Panel
	"%d driver is hidden.", "%d drivers are hidden.",
}
local WORDS = {
	["heard chat sellers selling summon trade public warlock list whisper"] = "gehoert kanal verkaeufer",
}

local function packSource()
	local lines = { "", "W.LocalePacks.deDE = function(L)" }
	for _, k in ipairs(KEYS) do lines[#lines + 1] = ("\tL[%q] = %q"):format(k, "[de] " .. k) end
	for k, v in pairs(WORDS) do lines[#lines + 1] = ("\tL[%q] = %q"):format(k, v) end
	lines[#lines + 1] = "end"
	return table.concat(lines, "\n")
end

-- a rider whose game client reads German (the made-up pack above) from login, with Settings open
local function germanRider(w)
	local extra = packSource()
	local r = w:addClient(T.TESTCHAR, { spot = "Orgrimmar", class = "MAGE", money = 100000, locale = "deDE", languageOn = true,
		allowMissing = not T.HAVE_UI,
		rewrite = function(addon, file, text)
			if addon == "Wuber" and file:gsub("\\", "/") == "Locales/deDE.lua" then return text .. extra end
			return nil
		end })
	T.settle(w)
	eq(r.W.Locale.Code(), "deDE", "the client plays in German")
	return r
end

local function openSettings(r, w)
	r.W.UI.Toggle(true)
	w:advance(3)
	r.W.UI.OpenSettings()
	w:advance(1)
	return r.W.UI.settings, r.W.Mod("UI.Settings.Rows"), r.W.Mod("UI.Settings.Find"), r.W.Mod("UI.Settings.Pages")
end

local function shows(r, text)
	return #r:findText(text, false, true) > 0
end

test("locale k settings: the home's lines and the footer read the client's language, numbers filled in", function()
	local w = T.newWorld()
	local r = germanRider(w)
	local st, Rows, Find = openSettings(r, w)
	ok(shows(r, "[de] Settings"), "the title is translated (" .. table.concat(r:visibleTexts(), " | ") .. ")")
	ok(shows(r, "[de] Riding"), "the Riding section's name is translated")
	eq(Find.summary("map"), "[de] Map pins [de] on · minimap [de] on", "Map pins and minimap, with the on/off words")
	local pct = Find.summary("window"):match("^%[de%] Size (%d+)%%")
	ok(pct ~= nil, "the window line reads [de] Size N% (" .. Find.summary("window") .. ")")
	eq(Rows.aboutText(), "[de] Wuber " .. tostring(r.W.VERSION or "") .. " · summons on demand · no website, no server.\n/wuber opens this app.",
		"the footer is one sentence with the version filled in")
	T.clean(w)
end)

test("locale k settings: counts and plurals read the client's language (reset toast, hidden drivers, gold per hour)", function()
	local w = T.newWorld()
	local r = germanRider(w)
	local st, Rows, Find, Pages = openSettings(r, w)
	Rows.resetDone(2, function() end, "same")
	w:advance(1)
	ok(shows(r, "[de] 2 settings reset."), "the reset toast is the plural key (" .. table.concat(r:visibleTexts(), " | ") .. ")")
	eq(Pages.timeFormat(25000), "[de] 3g / hour", "the time slider's value")
	r.W.PioneerNames = function() return { drivers = { "Ann", "Bob" }, riders = { "Cy" } } end
	local credits = Pages.creditsText()
	ok(credits and credits:find("[de] Drivers: Ann, Bob", 1, true) and credits:find("[de] Riders: Cy", 1, true), "the credits lines")
	r.W.db.hidden = { a = true, b = true }
	r.W.UI.UpdateSettings()
	local parent = st.hiddenRow:GetParent()
	eq(parent.desc:GetText(), "[de] 2 drivers are hidden.", "the hidden drivers' line (plural)")
	r.W.db.hidden = { a = true }
	r.W.UI.UpdateSettings()
	eq(parent.desc:GetText(), "[de] 1 driver is hidden.", "the hidden drivers' line (one)")
	T.clean(w)
end)

test("locale k settings: Check my game's result line reads the client's language", function()
	local w = T.newWorld()
	local r = germanRider(w)
	local st, Rows = openSettings(r, w)
	Rows.runCheck()
	local head = st.results.head:GetText()
	ok(head:find("^%[de%] All %d+ checks passed%. Your game runs Wuber fully%.$") or head:find("^%[de%] %d+ passed, %d+ not working %(Wuber works around them%)$")
		or head:find("^%[de%] All %d+ game checks passed"), "the result line is a translated key (" .. head .. ")")
	T.clean(w)
end)

test("locale k settings: the search finds a row by the words of the client's language and why it matched", function()
	local w = T.newWorld()
	local r = germanRider(w)
	local st, Rows, Find = openSettings(r, w)
	local list = Find.match("verkaeufer")
	ok(#list >= 1, "the German search words find a row")
	eq(list[1].label, "[de] Show sellers heard in chat (preview)", "the row is shown under its translated name")
	eq(Find.why({ "preis" }), "[de] matches: preis", "the grey line under a match")
	T.clean(w)
end)

test("locale k settings: an English client reads the same English words on the same screens", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local st, Rows, Find, Pages = openSettings(r, w)
	ok(shows(r, "Settings") and shows(r, "Riding"), "title and section")
	eq(Find.summary("map"), "Map pins on · minimap on", "Map pins and minimap")
	ok(Find.summary("window"):find("^Size %d+%%$") or Find.summary("window"):find("^Size %d+%% · wide pages "), "the window line")
	eq(Rows.aboutText(), "Wuber " .. tostring(r.W.VERSION or "") .. " · summons on demand · no website, no server.\n/wuber opens this app.", "the footer")
	Rows.resetDone(2, function() end, "same")
	Rows.resetDone(1, function() end, "same")
	w:advance(1)
	ok(shows(r, "1 setting reset.") or shows(r, "2 settings reset."), "the reset toast")
	eq(Pages.timeFormat(25000), "3g / hour", "the time slider's value")
	r.W.PioneerNames = function() return { drivers = { "Ann", "Bob" }, riders = { "Cy" } } end
	local credits = Pages.creditsText()
	ok(credits:find("Drivers: Ann, Bob", 1, true) and credits:find("Riders: Cy", 1, true), "the credits lines")
	r.W.db.hidden = { a = true, b = true }
	r.W.UI.UpdateSettings()
	eq(st.hiddenRow:GetParent().desc:GetText(), "2 drivers are hidden.", "hidden drivers (plural)")
	r.W.db.hidden = { a = true }
	r.W.UI.UpdateSettings()
	eq(st.hiddenRow:GetParent().desc:GetText(), "1 driver is hidden.", "hidden drivers (one)")
	eq(Find.why({ "price" }), "matches: price", "the grey line under a match")
	ok(#Find.match("sellers") >= 1, "an English word still finds the row")
	Rows.runCheck()
	local head = st.results.head:GetText()
	ok(head:find("^All %d+ checks passed%. Your game runs Wuber fully%.$") or head:find("^%d+ passed, %d+ not working %(Wuber works around them%)$")
		or head:find("^All %d+ game checks passed"), "the result line (" .. head .. ")")
	T.clean(w)
end)
