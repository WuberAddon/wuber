-- The English promise of the layout made for long translations: where the old code shrank or cut a long ENGLISH text, the
-- new grow or wrap branch must not fire on an English client (or on any client whose language is not shown). Four places a
-- review found, each with the input that showed it, plus a German client that still gets its room:
--   1. the console's rank line of a Chauffeur with 999 summons (UI/Driver/Console.lua);
--   2. the Finding screen's group sentence with a ten-letter driver name, and the Leave pill under it (UI/Rider/Confirm.lua);
--   3. the wizard's caster row "casts second · 12 shards · not heard lately" (UI/Driver/Wizard.lua);
--   4. the live tracker's line with a wide twelve-letter caster name (UI/Rider/Ride.lua).
-- The numbers an English client must show were read off the code before the localisation round (the same probes, run with
-- those four files as they were). Also: the reason filled into the "refuse" whisper follows "Write to other players in English".
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- a client whose game and Wuber are in German (the real German pack, the saved test switch on), or in English
local function client(w, name, class, german)
	local opts = { spot = "Orgrimmar", class = class, money = 100000, shards = 20, allowMissing = not T.HAVE_UI }
	if german then
		w:setLocale("deDE")
		opts.locale = "deDE"
		opts.saved = { Wuber = { languageTest = true } }
		opts.prepare = function(env) env.GetLocale = function() return "deDE" end end
	end
	local c = w:addClient(name, opts)
	T.settle(w)
	eq(c.W.Locale.Code(), german and "deDE" or "enUS", "the language Wuber shows")
	return c
end

-- the vertical offset of a widget's first anchor
local function offsetY(f) return (select(5, f:GetPoint(1))) end

---------------------------------------------------------------------------
-- 1. the rank line
---------------------------------------------------------------------------
local function rankProbe(german)
	local w = T.newWorld()
	local d = client(w, "Lockale", "WARLOCK", german)
	local W = d.W
	W.Char().rank = { n = 999, seen = {} }
	d.wide = true
	W.db.coach = true
	W.UI.WindowWide(true) -- the side pane shows beside the unfolded console
	T.openDrive(d)
	W.UI.ShowDrive("console")
	w:advance(1)
	W.Driver.RefreshNow()
	w:advance(1)
	W.Driver.RefreshNow()
	local word = d.W.L["Chauffeur"]
	local fs
	for _, f in ipairs(d:findText(word .. " \194\183 ", nil, true)) do
		if plain(f:GetText()):find("999", 1, true) then fs = f end
	end
	ok(fs, "the rank line is on the console (" .. tostring(word) .. ")")
	local out = { text = plain(fs:GetText()), lines = fs.wuberLines, wrapped = fs.wuberWrapped or false, px = fs.wuberPx,
		cardH = fs:GetParent():GetHeight() }
	T.clean(w)
	return out
end

-- (2.6.0, text fit group 6) English goes through the same rule as every language: a label the layout allows two lines takes them
-- when its words need them (the old English-only one-line size is gone)
test("locale k5 english layout: a Chauffeur's rank line takes the lines it needs in English as in German", function()
	local en = rankProbe(false)
	eq(en.text, "Chauffeur \194\183 999 summons \194\183 1 to Has The Knowledge", "English: the line")
	-- (F6: the English-only one-line size is gone: the label takes its second line, wrapped, as in German)
	eq(en.lines, 2, "English: the label takes a second line (the base let it have one only)")
	eq(en.wrapped, true, "English: it wraps (the base: it did not)")
	-- (F6: it wraps at 12 instead of shrinking to 11)
	eq(en.px, 12, "English: drawn at 12 (the base shrank it to 11)")
	eq(en.cardH, 68, "English: the card's height, as before")
	local de = rankProbe(true)
	ok(de.text:find("999", 1, true) and de.text ~= en.text, "German: the line is translated (" .. de.text .. ")")
	ok((de.lines or 1) >= 2, "German: the label may take the lines it needs (" .. tostring(de.lines) .. ")")
	eq(de.wrapped, true, "German: it wraps")
end)

---------------------------------------------------------------------------
-- 2. the group sentence and the Leave pill
---------------------------------------------------------------------------
local function groupProbe(german)
	local w = T.newWorld()
	local r = client(w, T.TESTCHAR, "MAGE", german)
	local W = r.W
	w:addBot("Moonshadow Runner")
	w:addBot("Sly Fox", { spot = "Orgrimmar" })
	w:group({ T.TESTCHAR, "Sly Fox" })
	w:advance(1)
	W.ride = { id = "r9", driver = "Moonshadow Runner", driverKey = "moonshadow runner", dest = "Undercity", price = 5000,
		state = "requesting", at = r.env.GetTime() }
	W.Fire("RIDE")
	W.UI.Toggle(true)
	w:advance(3)
	local s = W.UI.state.screens.finding
	ok(s and s.group and s.leave, "the Finding screen is built")
	-- the sentence takes two lines in the game (324 wide; the fake game counts lines only in its preview mode)
	s.group.GetNumLines = function() return 2 end
	s.update()
	local out = { text = plain(s.group:GetText()), shown = s.group:IsShown(), y = offsetY(s.leave), w = s.leave:GetWidth(), h = s.leave:GetHeight() }
	T.clean(w)
	return out
end

test("locale k5 english layout: the Leave pill moves up under a two-line group sentence in English as in German", function()
	local en = groupProbe(false)
	eq(en.text, "You're in a group. Leave it so Moonshadow can invite you.", "English: the sentence with a ten-letter name")
	eq(en.shown, true, "English: it shows")
	eq(en.y, 0, "English: the pill sits right under the two lines, as in German")
	eq(en.w, 130, "English: the pill's width, as before")
	eq(en.h, 32, "English: the pill's height")
	local de = groupProbe(true)
	ok(de.text:find("Moonshadow", 1, true) and de.text ~= en.text, "German: the sentence is translated (" .. de.text .. ")")
	eq(de.y, 0, "German: the pill sits right under the two lines")
end)

---------------------------------------------------------------------------
-- 3. the wizard's caster row
---------------------------------------------------------------------------
local function casterProbe(german)
	local w = T.newWorld()
	local d = client(w, "Lockale", "WARLOCK", german)
	local W = d.W
	local D, DR = W.Driver, W.Drive
	T.openDrive(d)
	ok(DR.AddPlainHelper("Zed Lock", "lock"), "a second Warlock joined the crew")
	local zk = W.Key("Zed Lock")
	-- he has Wuber, 12 shards and was not heard for a while
	local crew = DR.Crew
	DR.Crew = function(...)
		local list = crew(...)
		for _, m in ipairs(list) do
			if type(m) == "table" and m.key == zk then m.app, m.shards, m.silent = true, 12, true end
		end
		return list
	end
	D.SaveSummoners({ W.myKey, zk })
	D.ShowScreen("wizard", 3)
	w:advance(1)
	local wz = D.ui.subs.wizard
	local me, zed
	for _, r in ipairs(wz.summoners.list) do
		if r:IsShown() and r.p and r.p.key == zk then zed = r end
		if r:IsShown() and r.p and r.p.key == W.myKey then me = r end
	end
	ok(me and zed, "both Warlocks are rows")
	local out = { text = plain(zed.sub:GetText()), lines = zed.sub.wuberLines, wrapped = zed.sub.wuberWrapped or false, px = zed.sub.wuberPx,
		rowH = zed:GetHeight(), step = offsetY(me) - offsetY(zed), room = zed.sub.wuberRoom }
	DR.Crew = crew
	T.clean(w)
	return out
end

test("locale k5 english layout: a long English caster line takes the lines it needs, as in German", function()
	local en = casterProbe(false)
	eq(en.text, "casts second \194\183 12 shards \194\183 not heard lately", "English: the line")
	-- (F6: the label takes a second line, wrapped, as in German; the base kept one line)
	eq(en.lines, 2, "English: the label takes a second line (the base let it have one only)")
	eq(en.wrapped, true, "English: it wraps (the base: it did not)")
	eq(en.room, 178, "English: its room (the base: its anchors')")
	eq(en.px, 11, "English: drawn at the size it always had")
	-- (F6: the row grows by the second line, 50 to 54; the step of 56 still clears it)
	eq(en.rowH, 54, "English: the row grows with its second line (the base: 50)")
	eq(en.step, 56, "English: the rows step 56, as before")
	local de = casterProbe(true)
	ok(de.text:find("12", 1, true) and de.text ~= en.text, "German: the line is translated (" .. de.text .. ")")
	eq(de.lines, 2, "German: two lines")
	eq(de.wrapped, true, "German: it wraps")
	ok(de.rowH > 50, "German: the row grows with it (" .. tostring(de.rowH) .. ")")
end)

---------------------------------------------------------------------------
-- 4. the live tracker's line
---------------------------------------------------------------------------
local function trackerProbe(german)
	local w = T.newWorld()
	local r = client(w, T.TESTCHAR, "MAGE", german)
	local W = r.W
	W.SetAdvanced(true)
	W.ride = { id = "r6", driver = "Mia Runner", driverKey = "mia runner", dest = "Undercity", price = 5000, state = "accepted",
		at = r.env.GetTime(), ritual = { phase = "t", tapped = 0, need = 2, caster = "Mmmmmmmmmmmm" } }
	W.Fire("RIDE")
	W.UI.Toggle(true)
	w:advance(3)
	local k = W.UI.state.screens.found.kitchen
	ok(k and k:IsShown(), "the live tracker shows")
	local out = { text = plain(k.text:GetText()), lines = k.text.wuberLines, wrapped = k.text.wuberWrapped or false, px = k.text.wuberPx,
		cardH = k:GetHeight(), width = k.text:GetWidth() }
	T.clean(w)
	return out
end

test("locale k5 english layout: the tracker's line with a wide caster name takes the lines it needs in English as in German", function()
	local en = trackerProbe(false)
	eq(en.text, "Mmmmmmmmmmmm is getting ready", "English: the line with a wide twelve-letter name")
	-- (F6: the label takes a second line, wrapped, as in German; the base kept one line)
	eq(en.lines, 2, "English: the label takes a second line (the base let it have one only)")
	eq(en.wrapped, true, "English: it wraps (the base: it did not)")
	-- (F6: it wraps at 12 instead of shrinking to 11)
	eq(en.px, 12, "English: drawn at 12 (the base shrank it to 11)")
	eq(en.cardH, 36, "English: the card is 36 high, as before")
	eq(en.width, 224, "English: the label's width, as before")
	local de = trackerProbe(true)
	ok(de.text:find("Mmmmmmmmmmmm", 1, true) and de.text ~= en.text, "German: the line is translated (" .. de.text .. ")")
	eq(de.lines, 2, "German: the label may take two lines")
	eq(de.wrapped, true, "German: it wraps")
end)

---------------------------------------------------------------------------
-- the reason in the "refuse" whisper
---------------------------------------------------------------------------
test("locale k5 english layout: the refuse whisper's reason is English with 'Write to other players in English', else translated", function()
	local w = T.newWorld()
	local d = client(w, "Lockale", "WARLOCK", true)
	local W = d.W
	local DR = W.Drive
	DR.opts().tellBlocked = true -- (block and tell them: the refusal is what this test reads; Block quietly is the default)
	DR.Blacklist("Dan Miller", "", true)
	DR.Refuse("Dan Miller", "summon")
	local r = DR.refusals["dan miller"]
	ok(r, "the refusal waits to be told")
	eq(r.reason, "", "nothing translated is kept with the refusal")
	local german = DR.Text("refuse", r)
	ok(german:find("du stehst auf unserer Sperrliste", 1, true), "the switch off: the reason in German (" .. german .. ")")
	DR.opts().writeEnglish = true
	local english = DR.Text("refuse", r)
	ok(english:find("you are on our blocked list", 1, true), "the switch on: the reason in English (" .. english .. ")")
	ok(not english:find("Sperrliste", 1, true), "the switch on: no German word in the line")
	DR.opts().writeEnglish = nil
	-- a reason the driver wrote goes out as written, in both
	DR.refusals["dan miller"] = nil
	DR.Blacklist("Dan Miller", "kein Trinkgeld", true)
	w:advance(700)
	DR.Refuse("Dan Miller", "summon")
	ok(DR.Text("refuse", DR.refusals["dan miller"]):find("kein Trinkgeld", 1, true), "the driver's own reason, as written")
	T.clean(w)
	-- an English client: the English reason, as before
	local w2 = T.newWorld()
	local e = client(w2, "Lockale", "WARLOCK", false)
	e.W.Drive.opts().tellBlocked = true -- (block and tell them)
	e.W.Drive.Blacklist("Dan Miller", "", true)
	e.W.Drive.Refuse("Dan Miller", "summon")
	local line = e.W.Drive.Text("refuse", e.W.Drive.refusals["dan miller"])
	ok(line:find(": you are on our blocked list.", 1, true), "English client: " .. line)
	T.clean(w2)
end)
