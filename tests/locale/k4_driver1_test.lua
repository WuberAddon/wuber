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

test("locale k4 driver1: the Add pill grows for the German word and its name box makes room; the row is as wide as before", function()
	local out = {}
	for _, german in ipairs({ false, true }) do
		local w = T.newWorld()
		local d = client(w, german)
		T.settle(w)
		local W = d.W
		eq(W.Locale.Code(), german and "deDE" or "enUS", "the language")
		local INNER = 324 -- (a page's width between its margins)
		local WM = W.Mod("UI.Driver.Wizard")
		local box = WM.AddBox(d.env.UIParent, WM)
		box:Paint(WM.NameBox())
		box:SetPoint("TOPLEFT")
		box:Fit(INNER)
		out[#out + 1] = { pill = box.add:GetWidth(), field = box.field:GetWidth(), inner = INNER, label = box.add.label:GetText(),
			hint = W.Theme.FlowNeed(box.field.hint), room = box.field.hint:GetWidth(), under = box.add:GetTop() <= box.field:GetBottom() }
		T.clean(w)
	end
	local en, de = out[1], out[2]
	eq(en.label, "Add", "English: the pill's word")
	ok(math.abs(en.field + 8 + en.pill - en.inner) < 0.5, "English: the box and the pill fill the row")
	eq(de.label, "Hinzufügen", "German: the pill's word")
	ok(de.pill > en.pill, "German: the pill is wider than " .. en.pill .. " (" .. tostring(de.pill) .. ")")
	-- (version 3: beside the longer pill the box's own hint was cut, so the pill goes under the box)
	ok(de.under and not en.under, "German: the pill stands under the name box, English: beside it")
	ok(math.abs(de.field - de.inner) < 0.5, "German: the name box takes the whole row")
	for _, o in ipairs(out) do ok(o.hint <= o.room + 0.5, o.label .. ": the box holds its hint (" .. o.hint .. " in " .. o.room .. ")") end
end)

test("locale k4 driver1: the heat map drops its duplicate 'tap a square' hint", function()
	local w = T.newWorld()
	local d = client(w, false)
	T.settle(w)
	T.openDrive(d)
	d.W.Driver.ShowScreen("earnings")
	w:advance(2)
	local hm = d.W.UI.drive.screens.earnings.heat
	eq(hm.sub, nil, "duplicate tap-a-square sub removed")
	T.clean(w)
end)

test("locale k4 driver1: the Note | Gift ride buttons fill the row and hold their words, in English and in German", function()
	local out = {}
	for _, german in ipairs({ false, true }) do
		local w = T.newWorld()
		local a = client(w, german)
		w:advance(15)
		local W, DR = a.W, a.W.Drive
		local cs = { { name = "Dan Rider", key = "dan rider", state = "joined", source = "whisper", at = 0, price = 5000, paid = 0 } }
		DR.Sorted = function() return cs end
		DR.SyncRoster = function() end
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
		out[#out + 1] = { note = row.note:GetWidth(), gift = row.gift:GetWidth(), row = row:GetWidth(),
			needs = W.Theme.FitWidth(row.note.label, row.note.label:GetText()), giftNeeds = W.Theme.FitWidth(row.gift.label, row.gift.label:GetText()), word = row.note.label:GetText() }
		T.clean(w)
	end
	eq(out[1].word, "Edit note", "English: the note button's word")
	eq(out[2].word, "Notiz bearbeiten", "German: the note button's word")
	-- (3.0.0: the two stand side by side, equally wide, on the whole width of the sheet)
	for i, name in ipairs({ "English", "German" }) do
		local o = out[i]
		ok(o.note >= o.needs + 16, name .. ": the note button holds its word (" .. o.note .. " for " .. o.needs .. ")")
		ok(o.gift >= o.giftNeeds + 16, name .. ": the gift button holds its word (" .. o.gift .. " for " .. o.giftNeeds .. ")")
		ok(o.note + o.gift <= o.row and o.note + o.gift >= o.row - 16, name .. ": the two buttons fill the row")
	end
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
	-- (3.0.0: the place stands on its card by its name, with "Where I stand" under it)
	eq(s.spot:GetText(), german, "the sheet says where you stand by the client's name")
	eq(s.spotSub:GetText(), W.L["Where I stand"])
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
	eq(W.Driver.ui.sheets.sheet.spot:GetText(), "Stranglethorn Vale", "English: where you stand")
	T.clean(w)
end)
