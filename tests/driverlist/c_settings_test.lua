-- Driver list, Build C: Settings. Note for riders, What riders see about you, Show drivers' notes, their search words.
-- Loaded by tests/run.lua with its helper table T (tests/driverlist/ is found by name, no line needed there).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

local function open(driver, wide)
	local w = T.newWorld()
	local c = driver and T.driver(w, ANITA) or T.rider(w, TESTCHAR)
	T.settle(w)
	if driver then T.goOnline(c) w:advance(5) end
	c.W.db.coach = true
	if wide then c.wide = true c.W.db.fold = { v = 1, pages = {}, narrow = false } end
	c.W.UI.Toggle(true)
	w:advance(3)
	c.W.UI.OpenSettings(driver and "driving" or "riding")
	w:advance(1)
	return w, c, c.W.UI.settings
end
local function words(c) return c.W.Mod("UI.Settings.Rows").LISTWORDS end

test("driver list C: Note for riders saves per character, survives a reload, and empty means no note", function()
	local w, c, st = open(true)
	local f = st.controls.driverNote
	ok(f and f.edit, "the Note for riders box exists")
	eq(c.W.DriverList.Note(), nil, "empty by default: no note")
	c:type(f.edit, "Free for guildies")
	w:advance(0.5)
	eq(c.W.Char().driverNote, "Free for guildies", "saved on this character")
	eq(c.W.DriverList.Note(), "Free for guildies", "the note riders get")
	local c2 = w:reload(c)
	eq(c2.W.Char().driverNote, "Free for guildies", "kept after a reload")
	eq(c2.W.DriverList.Note(), "Free for guildies", "still the note after a reload")
	-- emptied: no note again
	c2.W.UI.OpenSettings("driving")
	w:advance(1)
	local f2 = c2.W.UI.settings.controls.driverNote
	c2:type(f2.edit, "")
	w:advance(0.5)
	eq(c2.W.DriverList.Note(), nil, "emptied: no note")
	T.clean(w)
end)

test("driver list C: a spammy note is refused with the reason, a good one is kept and sends no beacon at once", function()
	local w, c, st = open(true)
	local f = st.controls.driverNote
	c:type(f.edit, "Free for guildies")
	w:advance(0.5)
	local n0 = #T.msgs(w, "D", ANITA)
	c:type(f.edit, "WTS gold www.cheap.com")
	w:advance(0.5)
	eq(c.W.Char().driverNote, "Free for guildies", "the refused note changed nothing")
	local shown = f.stat:GetText()
	ok(shown:find("Not saved: ", 1, true), "the reason is shown: " .. tostring(shown))
	c:type(f.edit, "Group summons to raids")
	w:advance(0.5)
	eq(c.W.Char().driverNote, "Group summons to raids", "a good note is kept")
	eq(#T.msgs(w, "D", ANITA), n0, "no beacon went out because of the notes")
	eq(f.stat:GetText(), "", "the reason goes away")
	T.clean(w)
end)

test("driver list C: the line under the box says everyone sees the note; the full-beacon state shows its line", function()
	local w, c, st = open(true)
	local f = st.controls.driverNote
	local LW = words(c)
	eq(f.pub:GetText(), "Every Wuber user on your realm and faction sees this while you are open.", "the public line")
	eq(f.stat:GetText(), "", "no warning while the beacon fits")
	c.W.Mod("Net.Beacons").noteFull = true
	c.W.UI.UpdateSettings()
	eq(f.stat:GetText(), "Not sent right now: your beacon is full", "the full-beacon line")
	eq(LW.noteFull, "Not sent right now: your beacon is full", "the draft word")
	T.clean(w)
end)

local function rowFor(st, label)
	for _, r in ipairs(st.rows) do
		if r.label and r.label.GetText and r.label:GetText() == label then return r end
	end
end

for _, wide in ipairs({ false, true }) do
	test("driver list C: What riders see about you reads in full, " .. (wide and "unfolded" or "folded"), function()
		local w, c, st = open(true, wide)
		local LW = words(c)
		local r = rowFor(st, "What riders see about you")
		ok(r, "the block is a row of Driving")
		eq(r.desc:GetText(), LW.seenShort, "(3.0.0) the row says it in short")
		eq(r.wuberTip and r.wuberTip.text, LW.seenText, "and the whole text is its tooltip")
		ok(LW.seenText:find("which Wuber version you use", 1, true) and LW.seenText:find("Seen in the last 48 hours", 1, true), "every fact is in it")
		local st2 = rowFor(st, "List me in Wuber's starter list")
		ok(st2 and r:GetTop() >= st2:GetTop(), "above the starter row")
		ok(st2.wuberTip.text:find("Seen in the last 48 hours", 1, true), "the starter row's hint says it too")
		ok(r.desc:GetText() ~= r.wuberTip.text, "which does not repeat the row")
		T.clean(w)
	end)
end

test("driver list C: Helper list note uses checked time when present, loaded time otherwise", function()
	local madeTs = 1700000000
	local checkedTs = madeTs + 3600

	local w1 = T.newWorld()
	local c1 = T.driver(w1, T.BOB)
	T.settle(w1)
	local dateFn = c1.env.date or date
	local expectedLoaded = dateFn("%H:%M", madeTs)
	local expectedChecked = dateFn("%H:%M", checkedTs)
	c1.W.HelperListInfo = function() return { count = 12, drivers = 5, made = madeTs } end
	c1.W.SetAdvanced(true)
	c1.W.UI.Toggle(true)
	w1:advance(0.5)
	c1.W.UI.OpenSettings("driving")
	w1:advance(0.2)
	local note1 = c1.W.UI.settings.notes and c1.W.UI.settings.notes.helperList
	ok(note1 and note1.text and note1.text:GetText():find("loaded " .. expectedLoaded, 1, true), "without checked: shows loaded HH:MM")
	T.clean(w1)

	local w2 = T.newWorld()
	local c2 = T.driver(w2, T.BOB)
	T.settle(w2)
	c2.W.HelperListInfo = function() return { count = 12, drivers = 5, made = madeTs, checked = checkedTs } end
	c2.W.SetAdvanced(true)
	c2.W.UI.Toggle(true)
	w2:advance(0.5)
	c2.W.UI.OpenSettings("driving")
	w2:advance(0.2)
	local note2 = c2.W.UI.settings.notes and c2.W.UI.settings.notes.helperList
	ok(note2 and note2.text and note2.text:GetText():find("checked " .. expectedChecked, 1, true), "with checked: shows checked HH:MM")
	T.clean(w2)
end)

test("driver list C: Show drivers' notes off sets W.db.showDriverNotes = false, on clears it", function()
	local w, c, st = open(false)
	local sw = st.controls.showDriverNotes
	ok(sw, "the switch is on the Riding page")
	eq(sw.get(), true, "on by default")
	eq(c.W.db.showDriverNotes, nil, "nothing saved while on")
	c:scrollIntoView(sw) -- the rows above it fill the page: a player scrolls to it
	w:advance(0.2)
	c:clickOn(sw)
	w:advance(0.5)
	eq(c.W.db.showDriverNotes, false, "off: false")
	c:clickOn(sw)
	w:advance(0.5)
	eq(c.W.db.showDriverNotes, nil, "on again: cleared")
	T.clean(w)
end)

test("driver list C: Settings search finds note, privacy and see about you", function()
	local w, c, st = open(true)
	local Find = c.W.Mod("UI.Settings.Find")
	local function hit(q, label)
		for _, m in ipairs(Find.match(q)) do if m.label == label then return true end end
		return false
	end
	ok(hit("note", "Note for riders"), "note finds Note for riders")
	ok(hit("note", "Show drivers' notes"), "note finds Show drivers' notes")
	ok(hit("privacy", "What riders see about you"), "privacy finds the block")
	ok(hit("see about you", "What riders see about you"), "see about you finds the block")
	T.clean(w)
end)
