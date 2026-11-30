-- Guard tests for UI.Driver.Sheets, UI.Driver.Messages, UI.Driver.Customers,
-- UI.Settings.Pages, and UI.TipTexts (issue #271).
-- Loaded by tests/run.lua with its helper table T.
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
-- UI.TipTexts
---------------------------------------------------------------------------

-- guards Wuber/UI/TipTexts.lua:52 (swap and->or: try returns false when UI.Show returns false)
-- guards Wuber/UI/TipTexts.lua:92 (return -> nil: Show returns false when opener returns false)
test("mutation b13 driver tiptexts: Show returns false when UI.Show returns false", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local M = d.W.Mod("UI.TipTexts")
	local origShow = d.W.UI.Show
	d.W.UI.Show = function() return false end
	eq(M.Show("fly_or_summon"), false, "Show returns false when UI.Show returns false")
	d.W.UI.Show = origShow
	T.clean(w)
end)

-- guards Wuber/UI/TipTexts.lua:101 (cmp ==->~=: tabButton matches the named tab, not the first other tab)
test("mutation b13 driver tiptexts: Target for drive_setup returns the Drive tab button", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	d.W.db.coach = true
	d.W.UI.Toggle(true)
	w:advance(1)
	local M = d.W.Mod("UI.TipTexts")
	ok(M.Show("drive_setup"), "drive_setup opens")
	w:advance(1)
	local target = M.Target("drive_setup")
	local kit = d.W.Mod("UI.Kit").ui
	local driveBtn
	for _, tab in ipairs(kit.tabs or {}) do
		if tab.name == "Drive" then driveBtn = tab.button end
	end
	ok(driveBtn ~= nil, "Drive tab button exists")
	eq(target, driveBtn, "Target returns the Drive tab button specifically")
	T.clean(w)
end)

-- guards Wuber/UI/TipTexts.lua:108 (return -> nil: Target for fly_or_summon returns home.search when shown)
test("mutation b13 driver tiptexts: Target for fly_or_summon returns the home search box", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	r.W.db.coach = true
	local M = r.W.Mod("UI.TipTexts")
	ok(M.Show("fly_or_summon"), "fly_or_summon opens home")
	w:advance(1)
	local target = M.Target("fly_or_summon")
	local scr = r.W.Mod("UI.Window").screens
	eq(target, scr.home.search, "Target returns home.search")
	T.clean(w)
end)

-- guards Wuber/UI/TipTexts.lua:134 (swap and->or: Target returns nil when a target finder errors)
test("mutation b13 driver tiptexts: Target returns nil when finder errors", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local M = r.W.Mod("UI.TipTexts")
	local wm = r.W.Mod("UI.Window")
	local origScreens = wm.screens
	wm.screens = setmetatable({}, { __index = function() error("boom") end })
	eq(M.Target("fly_or_summon"), nil, "Target returns nil on finder error")
	wm.screens = origScreens
	T.clean(w)
end)

---------------------------------------------------------------------------
-- UI.Settings.Pages
---------------------------------------------------------------------------

-- guards Wuber/UI/Settings/Pages.lua:32 (return -> nil: timeFormat rounds copper to whole gold per hour)
test("mutation b13 driver settings pages: timeFormat rounds copper to gold per hour", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local Pages = r.W.Mod("UI.Settings.Pages")
	eq(Pages.timeFormat(25000), "3g / hour", "25000 copper rounds to 3g / hour")
	eq(Pages.timeFormat(120000), "12g / hour", "120000 copper is 12g / hour")
	T.clean(w)
end)

-- guards Wuber/UI/Settings/Pages.lua:73 (if cond negated: mayTravel returns false when not wasShown or wide)
-- guards Wuber/UI/Settings/Pages.lua:77 (return true->false: mayTravel returns true when folded and shown)
test("mutation b13 driver settings pages: mayTravel is true only when folded and already shown", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W = r.W
	W.UI.Toggle(true)
	w:advance(1)
	if W.UI.WindowWide then W.UI.WindowWide(false) end
	w:advance(1)
	local Pages = W.Mod("UI.Settings.Pages")
	eq(Pages.mayTravel(W.UI.state, false), false, "false when window was not shown")
	eq(Pages.mayTravel(W.UI.state, true), true, "true when folded and already shown")
	T.clean(w)
end)

-- guards Wuber/UI/Settings/Pages.lua:170 (drop statement: options page shows combat warning and does not open settings)
-- guards Wuber/UI/Settings/Pages.lua:175 (drop statement: options page sets overOptions when clicked out of combat)
test("mutation b13 driver settings pages: options page button warns in combat and opens settings out of combat", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W = r.W
	local Pages = W.Mod("UI.Settings.Pages")
	local f = Pages.optionsFrame()
	ok(f ~= nil and f.openBtn ~= nil, "options page and its Open button exist")
	f:SetPoint("CENTER", r.env.UIParent, "CENTER", 0, 0)
	f:Show()
	w:enterCombat(r)
	r:clickOn(f.openBtn)
	eq(plain(f.status:GetText()), "In combat. Try again when it ends.", "combat message shown")
	eq(W.UI.IsShown(), false, "window stays closed in combat")
	w:leaveCombat(r)
	r:clickOn(f.openBtn)
	w:advance(1)
	eq(plain(f.status:GetText()), "", "status cleared out of combat")
	eq(W.UI.state.overOptions, true, "overOptions set")
	ok(W.UI.IsShown(), "settings window opened")
	T.clean(w)
end)

-- guards Wuber/UI/Settings/Pages.lua:259 (local n: creditsText formats pioneer drivers and riders)
-- guards Wuber/UI/Settings/Pages.lua:263 (return -> nil: creditsText returns formatted credits)
test("mutation b13 driver settings pages: creditsText formats pioneer names and returns nil when empty", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W = r.W
	local Pages = W.Mod("UI.Settings.Pages")
	local origPioneers = W.PioneerNames
	W.PioneerNames = function() return { drivers = { "Alpha" }, riders = { "Beta" } } end
	local txt = plain(Pages.creditsText())
	ok(txt and txt:find("Drivers: Alpha", 1, true), "drivers listed in credits")
	ok(txt and txt:find("Riders: Beta", 1, true), "riders listed in credits")
	W.PioneerNames = function() return { drivers = {}, riders = {} } end
	eq(Pages.creditsText(), nil, "nil when both lists are empty")
	W.PioneerNames = origPioneers
	T.clean(w)
end)

-- guards Wuber/UI/Settings/Pages.lua:280 (if cond negated: sectionRanges includes only shown sections)
test("mutation b13 driver settings pages: sectionRanges returns shown sections in order", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W = r.W
	W.UI.OpenSettings("window")
	w:advance(1)
	local Pages = W.Mod("UI.Settings.Pages")
	local ranges = Pages.sectionRanges()
	ok(#ranges >= 3, "at least 3 sections shown")
	local hasRiding, hasDriving = false, false
	for _, sec in ipairs(ranges) do
		if sec.key == "riding" then hasRiding = true end
		if sec.key == "driving" then hasDriving = true end
		ok(sec.bottom >= sec.top, "section bottom >= top for " .. tostring(sec.key))
	end
	ok(hasRiding, "riding section included")
	ok(not hasDriving, "driving section hidden for non-warlock rider")
	T.clean(w)
end)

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

---------------------------------------------------------------------------
-- UI.Driver.Messages
---------------------------------------------------------------------------

-- guards Wuber/UI/Driver/Messages.lua:409 (SetTextColor red when length >= lim - 20)
-- guards Wuber/UI/Driver/Messages.lua:416 (show spam reason and disable Save)
test("mutation b13 driver messages: preview disables Save on spam draft and turns meter red near limit", function()
	local w, d, W = openDriverConsole(false)
	W.Driver.ShowScreen("messages")
	w:advance(1)
	local s = W.UI.drive.screens.messages
	s.edit("greet")
	w:advance(1)
	local e = s.editor
	local origSpam = W.Drive.TemplateSpam
	W.Drive.TemplateSpam = function() return "gold selling" end
	e.field:SetText("buy gold cheap")
	s.preview()
	ok(e.why:IsShown(), "spam warning shown")
	eq(e.save.inactive, true, "Save disabled on spam draft")
	W.Drive.TemplateSpam = origSpam

	-- short draft uses muted color, near limit (>= 170 chars for 190 limit) turns meter red
	e.field:SetText("hi")
	s.preview()
	local mR, mG, mB = e.meter:GetTextColor()
	local mr, mg, mb = W.Theme.RGB("muted")
	eq(mR, mr, "meter muted r on short draft")
	eq(mG, mg, "meter muted g on short draft")
	eq(mB, mb, "meter muted b on short draft")
	e.field:SetText(string.rep("a", 175))
	s.preview()
	local rCol, gCol, bCol = e.meter:GetTextColor()
	local rr, gg, bb = W.Theme.RGB("red")
	eq(rCol, rr, "meter red r near limit")
	eq(gCol, gg, "meter red g near limit")
	eq(bCol, bb, "meter red b near limit")
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Messages.lua:535 (swap and->or: onBack returns to list in Advanced mode, leaves in Simple mode)
-- guards Wuber/UI/Driver/Messages.lua:537 (return true->false: onBack returns true in Advanced mode)
test("mutation b13 driver messages: onBack returns to list in Advanced mode and leaves in Simple mode", function()
	local w, d, W = openDriverConsole(false)
	W.Driver.ShowScreen("messages")
	w:advance(1)
	local s = W.UI.drive.screens.messages
	s.edit("advert")
	w:advance(1)
	eq(s.onBack(), true, "onBack returns true in Advanced mode")
	eq(s.kind, nil, "kind cleared back to list")
	s.edit("advert")
	w:advance(1)
	local origAdv = W.Advanced
	W.Advanced = function() return false end
	eq(s.onBack(), false, "onBack returns false in Simple mode")
	W.Advanced = origAdv
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Messages.lua:606 (drop statement: Unblock button unblacklists the player)
-- guards Wuber/UI/Driver/Messages.lua:618 (right header shows blocked count)
test("mutation b13 driver messages: blocked screen shows count and Unblock removes player", function()
	local w, d, W = openDriverConsole(false)
	W.Drive.Blacklist("Bad Rider", "left unpaid")
	W.Driver.ShowScreen("blocked")
	w:advance(1)
	local s = W.UI.drive.screens.blocked
	eq(plain(s.right:GetText()), "1 player", "header shows 1 player")
	local row = s.rows.list[1]
	ok(row and row:IsShown(), "blocked row shown")
	d:clickOn(row.btn)
	w:advance(1)
	eq(plain(s.right:GetText()), "", "header cleared after unblock")
	ok(s.empty:IsShown(), "empty card shown after unblock")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- UI.Driver.Customers
---------------------------------------------------------------------------

-- guards Wuber/UI/Driver/Customers.lua:88 (tipped % calculation in factsText)
-- guards Wuber/UI/Driver/Customers.lua:90 (no tip when lastTip == 0)
test("mutation b13 driver customers: CustomerFacts formats tip percentage and no-tip rides", function()
	local w, d, W = openDriverConsole(false)
	local D, DR = W.Driver, W.Drive
	local origFacts = DR.CustomerFacts
	DR.CustomerFacts = function(name)
		if name == "Tipper" then
			return { rides = 2, last = 1700000000, place = "Orgrimmar", lastTip = 2500, lastPrice = 10000, tipTotal = 5000 }
		end
		return { rides = 1, last = 1700000000, place = "Ratchet", lastTip = 0, lastPrice = 10000, tipTotal = 0 }
	end
	local t1 = plain(D.CustomerFacts("Tipper"))
	ok(t1:find("(25%)", 1, true), "tip percentage rounded to 25%: " .. t1)
	ok(t1:find("tipped in all", 1, true), "total tipped shown for 2 rides: " .. t1)
	local t2 = plain(D.CustomerFacts("Dry"))
	ok(t2:find("no tip", 1, true), "no tip shown when lastTip is 0: " .. t2)
	DR.CustomerFacts = origFacts
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Customers.lua:411 (empty Save over existing note asks confirmation first, then removes)
-- guards Wuber/UI/Driver/Customers.lua:424 (SetNote called on second click to remove)
test("mutation b13 driver customers: Note sheet requires second Save click to remove an existing note", function()
	local w, d, W = openDriverConsole(false)
	local D, DR = W.Driver, W.Drive
	DR.SetNote("Regular Joe", "good tipper")
	ok(D.ShowSheet("note", { name = "Regular Joe" }), "note sheet opens")
	w:advance(1)
	local s = D.ui.sheets.note
	s.field:SetText("")
	d:clickOn(s.save)
	w:advance(0.2)
	eq(plain(s.save.label:GetText()), "Remove note?", "first empty Save asks confirmation")
	ok(s.frame.open, "sheet stays open for confirmation")
	eq(DR.BookEntry("Regular Joe").note, "good tipper", "note not removed on first click")
	d:clickOn(s.save)
	w:advance(0.2)
	eq(DR.BookEntry("Regular Joe") and DR.BookEntry("Regular Joe").note, nil, "note removed on second click")
	eq(s.frame.open, false, "sheet closes after removal")
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Customers.lua:457 (serveLook shows hold pill only in Advanced mode when rider owes)
-- guards Wuber/UI/Driver/Customers.lua:469 (serveClick toggles SetServeHold)
test("mutation b13 driver customers: Note sheet shows Don't serve pill for owing rider and toggles hold", function()
	local w, d, W = openDriverConsole(false)
	local D, DR = W.Driver, W.Drive
	local origOwes = DR.OwesFare
	DR.OwesFare = function(name) return name == "Ower" end
	ok(D.ShowSheet("note", { name = "Ower" }), "note sheet opens for owing rider")
	w:advance(1)
	local s = D.ui.sheets.note
	ok(s.serve:IsShown(), "Don't serve pill shown for owing rider")
	eq(DR.ServeHold("Ower"), nil, "no hold initially")
	d:clickOn(s.serve)
	w:advance(0.2)
	ok(DR.ServeHold("Ower") ~= nil, "hold set after clicking Don't serve pill")
	d:clickOn(s.serve)
	w:advance(0.2)
	eq(DR.ServeHold("Ower"), nil, "hold lifted on second click")
	DR.OwesFare = origOwes
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Customers.lua:241 (CustomerPick gifted second click reports already gifted)
test("mutation b13 driver customers: CustomerPick gifted stamps once and warns on second pick", function()
	local w, d, W = openDriverConsole(false)
	local D = W.Driver
	local menu = { c = { name = "Gift Rider" }, frame = { Close = function() end } }
	local toasts = {}
	local origToast = W.UI.Toast
	W.UI.Toast = function(msg, kind) toasts[#toasts + 1] = { text = msg, kind = kind } end
	eq(D.CustomerPick(menu, "gifted"), true, "first gifted pick handled")
	eq(D.CustomerPick(menu, "gifted"), true, "second gifted pick handled")
	W.UI.Toast = origToast
	local sawFirst, sawAlready = false, false
	for _, t in ipairs(toasts) do
		local msg = tostring(t.text or "")
		if msg:find("stamped gifted", 1, true) then sawFirst = true end
		if msg:find("was already gifted", 1, true) then sawAlready = true end
	end
	ok(sawFirst, "first pick toasted stamped gifted")
	ok(sawAlready, "second pick toasted already gifted")
	T.clean(w)
end)
