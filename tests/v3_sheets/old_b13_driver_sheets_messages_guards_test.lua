-- Cases taken out of tests/mutation/b13_driver_sheets_messages_guards_test.lua when version 3 was split up: they look at the screens of the part "sheets" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function openDriverConsole(wide)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	local W = d.W
	W.db.coach = true
	W.Char().wizard = true
	if W.UI.WindowWide then W.UI.WindowWide(wide == true) end
	T.openDrive(d)
	W.UI.ShowDrive("console")
	w:advance(1)
	return w, d, W
end

---------------------------------------------------------------------------
-- UI.Driver.Sheets
---------------------------------------------------------------------------

-- guards Wuber/UI/Driver/Sheets.lua:150 (drop statement: invalid price disables Save)
-- guards Wuber/UI/Driver/Sheets.lua:152 (drop statement: below-floor price warns with lowest fare note)
test("mutation b13 driver sheets: price sheet rejects invalid price and warns below floor", function()
	local w, d, W = openDriverConsole(false)
	local D = W.Driver
	ok(D.ShowSheet("sheet"), "price sheet opens")
	w:advance(1)
	local s = W.UI.drive.screens.sheet
	s.price:SetText("notamoney")
	eq(s.check(), false, "invalid price fails check")
	eq(s.save.inactive, true, "Save disabled on invalid price")
	s.price:SetText("10s")
	eq(s.check(), true, "below-floor price passes check (clamped on save)")
	ok(plain(s.priceNote:GetText()):find("it'll be", 1, true), "below-floor note explains clamping")
	eq(s.save.inactive, false, "Save enabled on below-floor price")
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Sheets.lua:254 (copper = floor: saving below-floor price clamps to MIN_PRICE)
-- guards Wuber/UI/Driver/Sheets.lua:262 (destWords saved in choose mode)
test("mutation b13 driver sheets: price sheet Save clamps below-floor price and saves choose dest", function()
	local w, d, W = openDriverConsole(false)
	local D = W.Driver
	ok(D.ShowSheet("sheet"), "price sheet opens")
	w:advance(1)
	local s = W.UI.drive.screens.sheet
	s.price:SetText("10s")
	s.where:SetValue("choose")
	s.mode = "choose"
	s.layout()
	s.search:SetText("Undercity")
	s.also:SetText("uc, under city")
	d:clickOn(s.save)
	w:advance(1)
	eq(W.Char().price, W.MIN_PRICE or 5000, "saved price clamped to MIN_PRICE")
	eq(W.Char().dest, "Undercity", "saved dest in choose mode")
	eq(W.Char().destWords, "uc, under city", "saved destWords in choose mode")
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Sheets.lua:191 (drop statement: multi-station mode shows Right now with station places)
test("mutation b13 driver sheets: price sheet shows multi-station summary when 2+ stations exist", function()
	local w, d, W = openDriverConsole(false)
	local D = W.Driver
	local origStations = D.Stations
	D.Stations = function()
		return { { place = "Undercity" }, { place = "Orgrimmar" } }
	end
	ok(D.ShowSheet("sheet"), "price sheet opens")
	w:advance(1)
	local s = W.UI.drive.screens.sheet
	eq(s.isMulti, true, "isMulti is true with 2 stations")
	ok(s.multi:IsShown(), "multi heading shown")
	eq(plain(s.multiSub:GetText()), "Right now: Undercity · Orgrimmar", "multiSub lists both station places")
	D.Stations = origStations
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Sheets.lua:324 (local nh: gflist sheet fills in destination in Group Finder note)
test("mutation b13 driver sheets: gflist sheet formats note with destination", function()
	local w, d, W = openDriverConsole(false)
	local D = W.Driver
	W.Drive.SetDest("Booty Bay")
	ok(D.ShowSheet("gflist"), "gflist sheet opens")
	w:advance(1)
	local s = D.ui.sheets.gflist
	ok(plain(s.note.wuberText or s.note:GetText()):find("Booty Bay", 1, true), "gflist note includes destination")
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Sheets.lua:400 (toast when crew is full on raidpick)
test("mutation b13 driver sheets: raidpick warns when crew is full", function()
	local w, d, W = openDriverConsole(false)
	local D, DR = W.Driver, W.Drive
	local c = W.Char()
	c.crew = {}
	for i = 1, (DR.CREW_MAX or 8) do
		c.crew[i] = { name = "Lock" .. i, key = "lock" .. i }
	end
	local origRaidWarlocks = DR.RaidWarlocks
	DR.RaidWarlocks = function()
		return { { key = "extra lock", name = "Extra Lock", app = false, shards = 5 } }
	end
	ok(D.ShowSheet("raidpick"), "raidpick sheet opens")
	w:advance(1)
	local s = W.UI.drive.screens.raidpick
	local extraRow
	for _, r in ipairs(s.rows.list or {}) do
		if r:IsShown() and r.p and r.p.key == "extra lock" then extraRow = r end
	end
	ok(extraRow ~= nil, "extra warlock row shown")
	local toasts = {}
	local origToast = W.UI.Toast
	W.UI.Toast = function(msg, kind) toasts[#toasts + 1] = { text = msg, kind = kind } end
	d:clickOn(extraRow.toggle)
	w:advance(1)
	W.UI.Toast = origToast
	local foundFull = false
	for _, t in ipairs(toasts) do
		if tostring(t.text or ""):find("Crew is full", 1, true) then foundFull = true end
	end
	ok(foundFull, "Crew is full toast shown")
	DR.RaidWarlocks = origRaidWarlocks
	T.clean(w)
end)
