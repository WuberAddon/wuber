-- Wave 4 of the localisation round, the driver screens (Messages, Customers, Wizard, Earnings, Sheets, Crew, Console):
--   1. text that did not fit in German is given room only when it needs it: the Add pill and its name box, the Note | Gifted
--      buttons, the heat map's hint; an English client keeps every size and position it had;
--   2. place names are shown as the client names them (a zone of the map), while the English name stays what is searched,
--      saved and sent.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- a Warlock whose game and Wuber are in German (the real German pack, the saved test switch on), or in English
local function client(w, german)
	if not german then
		return w:addClient("Lockale", { spot = "Orgrimmar", class = "WARLOCK", money = 100000, shards = 20, allowMissing = not T.HAVE_UI })
	end
	w:setLocale("deDE")
	return w:addClient("Lockale", { spot = "Orgrimmar", class = "WARLOCK", money = 100000, shards = 20, locale = "deDE",
		allowMissing = not T.HAVE_UI, saved = { Wuber = { languageTest = true } },
		prepare = function(env) env.GetLocale = function() return "deDE" end end })
end

test("locale k4 driver1: the Add pill grows for the German word and its name box gives way; English keeps 84", function()
	local out = {}
	for _, german in ipairs({ false, true }) do
		local w = T.newWorld()
		local d = client(w, german)
		T.settle(w)
		local W = d.W
		eq(W.Locale.Code(), german and "deDE" or "enUS", "the language")
		local INNER = W.Mod("UI.Driver.Screens").INNER
		local box = W.Mod("UI.Driver.Wizard").addByName(d.env.CreateFrame("Frame", nil, d.env.UIParent), function() end)
		out[#out + 1] = { pill = box.add:GetWidth(), field = box.field:GetWidth(), inner = INNER, label = box.add.label:GetText() }
		T.clean(w)
	end
	local en, de = out[1], out[2]
	eq(en.label, "Add", "English: the pill's word")
	eq(en.pill, 84, "English: the pill is 84 wide, as before")
	eq(en.field, en.inner - 92, "English: the name box is as before")
	eq(de.label, "Hinzufügen", "German: the pill's word")
	ok(de.pill > 84, "German: the pill is wider than 84 (" .. tostring(de.pill) .. ")")
	eq(de.field, de.inner - 8 - de.pill, "German: the name box takes what is left of the row")
end)

test("locale k4 driver1: the heat map's hint takes two lines in German and one in English", function()
	local out = {}
	for _, german in ipairs({ false, true }) do
		local w = T.newWorld()
		local d = client(w, german)
		T.settle(w)
		T.openDrive(d)
		d.W.Driver.ShowScreen("earnings")
		w:advance(2)
		local hm = d.W.UI.drive.screens.earnings.heat
		out[#out + 1] = { text = hm.sub:GetText(), lines = hm.sub.wuberLines, width = hm.sub:GetWidth() }
		T.clean(w)
	end
	eq(out[1].text, "tap a square", "English: the hint")
	eq(out[1].lines, nil, "English: one line, as before")
	eq(out[1].width, 84, "English: its 84 wide box")
	eq(out[2].text, "tippe auf ein Quadrat", "German: the hint")
	eq(out[2].lines, 2, "German: two lines")
end)

test("locale k4 driver1: the Note | Gifted buttons share the row by what their words need in German; English keeps 132 | 180", function()
	local out = {}
	for _, german in ipairs({ false, true }) do
		local w = T.newWorld()
		local a = client(w, german)
		w:advance(15)
		local W, DR = a.W, a.W.Drive
		local cs = { { name = "Dan Rider", key = "dan rider", state = "lead", source = "whisper", at = 0, price = 5000, paid = 0 } }
		DR.Sorted = function() return cs end
		DR.customers = { ["dan rider"] = cs[1] }
		DR.IsOpen = function() return true end
		W.UI.WindowWide(false)
		T.openDrive(a)
		W.UI.ShowDrive("console")
		w:advance(2)
		DR.SetNote("Dan Rider", "likes the front seat")
		W.Driver.ShowSheet("menu", cs[1])
		w:advance(3)
		local row = W.Driver.ui.sheets.menu.items.custnote
		out[#out + 1] = { note = row.note:GetWidth(), gift = row.gift:GetWidth(), word = row.note.label:GetText() }
		T.clean(w)
	end
	eq(out[1].word, "Edit note", "English: the note button's word")
	eq(out[1].note, 132, "English: the note button is 132 wide, as before")
	eq(out[1].gift, 180, "English: the gift button is 180 wide, as before")
	eq(out[2].word, "Notiz bearbeiten", "German: the note button's word")
	ok(out[2].note > 132, "German: the note button is wider (" .. tostring(out[2].note) .. ")")
	eq(out[2].note + out[2].gift, 312, "German: the two buttons still fill the row")
end)

-- a zone whose German name differs from its English one (the fake German client knows the map names)
local function zoneOf(c)
	for _, p in ipairs(c.W.PLACES) do
		local info = p.kind == "zone" and p.mapID and c.env.C_Map.GetMapInfo(p.mapID)
		if info and info.name ~= p.name then return p, info.name end
	end
end

test("locale k4 driver1: a place is shown by the client's name in German and stays English where it is searched and saved", function()
	local w = T.newWorld()
	local d = client(w, true)
	T.settle(w)
	T.openDrive(d)
	local W = d.W
	local zone, german = zoneOf(d)
	ok(zone, "a zone with a German name")
	W.DestHere = function() return zone.name end
	W.Driver.ShowSheet("sheet")
	w:advance(3)
	local s = W.Driver.ui.sheets.sheet
	eq(s.hereText:GetText(), W.Lf("Right now: %s", german), "the sheet says where you stand by the client's name")
	-- choose a place: the chip shows the client's name, the box and the save take the English one
	s.mode = "choose"
	s.layout()
	s.search:SetText(zone.name)
	s.results(zone.name)
	local chip
	for _, h in ipairs(s.hits) do if h.place == zone.name then chip = h end end
	ok(chip, "a chip for the zone")
	eq(chip.label:GetText(), german, "the chip shows the client's name")
	eq(chip.place, zone.name, "the chip's place is the English name")
	d:clickOn(chip)
	eq(s.search:Text(), zone.name, "the search box holds the English name")
	s.commit()
	eq(W.Drive.char().dest, zone.name, "the saved place is the English name")
	T.clean(w)
end)

test("locale k4 driver1: control, an English client shows the English place", function()
	local w = T.newWorld()
	local d = client(w, false)
	T.settle(w)
	T.openDrive(d)
	local W = d.W
	W.DestHere = function() return "Stranglethorn Vale" end
	W.Driver.ShowSheet("sheet")
	w:advance(3)
	eq(W.Driver.ui.sheets.sheet.hereText:GetText(), "Right now: Stranglethorn Vale", "English: where you stand")
	T.clean(w)
end)
